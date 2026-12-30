/* Host test of _od_suspend_noirq() and _od_resume_noirq() in omap_device.c, see scripts/test_od_noirq.py */
#include <errno.h>
#include <stdbool.h>
#include <stdio.h>

#define BUS_NOTIFY_BOUND_DRIVER		4
#define OMAP_DEVICE_STATE_ENABLED	1
#define OMAP_DEVICE_STATE_IDLE		2
#define OMAP_DEVICE_SUSPENDED		1

struct omap_device { int _driver_status, _state, flags; };
struct device { struct omap_device od; bool rpm_suspended, needs_force_resume; int usage; };
struct platform_device { struct device dev; };

/* When the driver itself calls pm_runtime_force_suspend(): never, in suspend_noirq or in suspend_late */
enum { NEVER, NOIRQ, LATE };

static int bad, force, suspends, resumes;
static const char *name;

#define CHECK(c, ...) do { if (!(c)) { bad = 1; printf("FAIL %s, line %d: ", name, __LINE__); printf(__VA_ARGS__); puts(""); } } while (0)
#define to_platform_device(d)		((struct platform_device *)(d))
#define to_omap_device(p)		(&(p)->dev.od)
#define pm_runtime_status_suspended(d)	((d)->rpm_suspended)

static int omap_device_idle(struct platform_device *pdev)
{
	CHECK(pdev->dev.od._state == OMAP_DEVICE_STATE_ENABLED, "idled twice");
	pdev->dev.od._state = OMAP_DEVICE_STATE_IDLE;
	return 0;
}

static int omap_device_enable(struct platform_device *pdev)
{
	CHECK(pdev->dev.od._state != OMAP_DEVICE_STATE_ENABLED, "enabled twice");
	pdev->dev.od._state = OMAP_DEVICE_STATE_ENABLED;
	return 0;
}

/* The driver's runtime callbacks use its registers */
static int pm_generic_runtime_suspend(struct device *dev)
{
	CHECK(dev->od._state == OMAP_DEVICE_STATE_ENABLED, "registers used without a clock in suspend");
	suspends++;
	return 0;
}

static int pm_generic_runtime_resume(struct device *dev)
{
	CHECK(dev->od._state == OMAP_DEVICE_STATE_ENABLED, "registers used without a clock in resume");
	resumes++;
	return 0;
}

/* As in drivers/base/power/runtime.c; the callback is the PM domain's _od_runtime_suspend() */
static int pm_runtime_force_suspend(struct device *dev)
{
	if (dev->rpm_suspended || dev->needs_force_resume)
		return 0;
	pm_generic_runtime_suspend(dev);
	omap_device_idle(to_platform_device(dev));
	if (dev->usage <= 1)
		dev->rpm_suspended = true;
	else
		dev->needs_force_resume = true;
	return 0;
}

static int pm_runtime_force_resume(struct device *dev)
{
	if (!dev->needs_force_resume)
		return 0;
	omap_device_enable(to_platform_device(dev));
	pm_generic_runtime_resume(dev);
	dev->needs_force_resume = false;
	return 0;
}

static int pm_generic_suspend_noirq(struct device *dev)
{
	return force == NOIRQ ? pm_runtime_force_suspend(dev) : 0;
}

static int pm_generic_resume_noirq(struct device *dev)
{
	return force == NOIRQ ? pm_runtime_force_resume(dev) : 0;
}

#include "od-noirq-extract.h"

/* One suspend and resume; usage counts the core's own reference, so 2 is a device in use */
static void cycle(const char *n, int when, int usage, bool suspended, int calls)
{
	struct platform_device p = { .dev = {
		.od = { BUS_NOTIFY_BOUND_DRIVER, suspended ? OMAP_DEVICE_STATE_IDLE : OMAP_DEVICE_STATE_ENABLED, 0 },
		.rpm_suspended = suspended, .usage = usage } };

	name = n;
	force = when;
	suspends = resumes = 0;
	if (force == LATE)
		pm_runtime_force_suspend(&p.dev);
	CHECK(!_od_suspend_noirq(&p.dev), "suspend failed");
	CHECK(p.dev.od._state == OMAP_DEVICE_STATE_IDLE, "still enabled in suspend");
	CHECK(suspends == calls, "%d runtime suspends, not %d", suspends, calls);
	CHECK(!_od_resume_noirq(&p.dev), "resume failed");
	if (force == LATE)
		pm_runtime_force_resume(&p.dev);
	CHECK(!p.dev.od.flags && !p.dev.needs_force_resume, "state left over");
	CHECK((p.dev.od._state == OMAP_DEVICE_STATE_ENABLED) == !p.dev.rpm_suspended, "clock and runtime PM disagree");
	CHECK(resumes == (p.dev.rpm_suspended ? 0 : calls), "%d runtime resumes", resumes);
}

int main(void)
{
	cycle("active device", NEVER, 2, false, 1);
	cycle("suspended device", NEVER, 1, true, 0);
	cycle("force suspend in noirq, in use (I2C)", NOIRQ, 2, false, 1);
	cycle("force suspend in noirq, not in use", NOIRQ, 1, false, 1);
	cycle("force suspend in late, in use", LATE, 2, false, 1);
	cycle("force suspend in late, not in use", LATE, 1, false, 1);
	cycle("force suspend, already suspended", NOIRQ, 1, true, 0);
	if (!bad)
		puts("omap_device noirq: ok");
	return bad;
}
