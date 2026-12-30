/* Host test of the start, stop, suspend and resume code in twl4030_wdt.c, see scripts/test_twl_wdt.py */
#include <stdbool.h>
#include <stdio.h>

#define TWL_MODULE_PM_RECEIVER	0
#define TWL4030_WATCHDOG_CFG_REG_OFFS	0x3
#define TWL4030_WDT_MAX_TIMEOUT	30
#define TWL4030_WDT_SLEEP_SECS	25
#define WDOG_HW_RUNNING		3
#define WDOG_ACTIVE		0
#define container_of(p, t, m)	((t *)((char *)(p) - __builtin_offsetof(t, m)))
#define __maybe_unused		__attribute__((unused))

typedef unsigned char u8;
struct device { void *data; };
struct watchdog_device { unsigned int timeout; unsigned long status; };

static int bad, reg, fail_after;	/* reg: the counter in the TWL */
static bool can_stop, ti_sysc_wdt_in_suspend __maybe_unused;
static unsigned int limit;
static const char *name;

#define CHECK(c, ...) do { if (!(c)) { bad = 1; printf("FAIL %s, line %d: ", name, __LINE__); printf(__VA_ARGS__); puts(""); } } while (0)

static void *dev_get_drvdata(struct device *dev) { return dev->data; }
static void set_bit(int n, unsigned long *p) { *p |= 1UL << n; }
static bool watchdog_active(struct watchdog_device *w) { return w->status & (1UL << WDOG_ACTIVE); }
static void omap_pm_limit_suspend(unsigned int s) { limit = s; }

static int io(void) { return fail_after && !--fail_after ? -5 : 0; }

static int twl_i2c_write_u8(int mod, u8 val, u8 r)
{
	int e = io();

	CHECK(mod == TWL_MODULE_PM_RECEIVER && r == 3, "wrong register");
	if (!e && (val || can_stop))
		reg = val;
	return e;
}

static int twl_i2c_read_u8(int mod, u8 *val, u8 r)
{
	int e = io();

	CHECK(mod == TWL_MODULE_PM_RECEIVER && r == 3, "wrong register");
	if (!e)
		*val = reg;
	return e;
}

#include "twl-wdt-extract.h"

static struct twl4030_wdt t;
static struct device dev = { &t };

static void setup(const char *n, bool stoppable, bool active, unsigned int timeout)
{
	name = n;
	can_stop = stoppable;
	t = (struct twl4030_wdt){ .wdt = { .timeout = timeout } };
	if (active)
		set_bit(WDOG_ACTIVE, &t.wdt.status);
	reg = 12;	/* left running by the boot loader or a feeder */
	limit = fail_after = 0;
}

#define HW_RUNNING	(t.wdt.status & (1UL << WDOG_HW_RUNNING))

int main(void)
{
	setup("TWL4030, stop", true, false, 30);
	CHECK(!twl4030_wdt_stop(&t.wdt) && !reg && !HW_RUNNING, "reg %d", reg);

	setup("TWL5031, stop", false, false, 30);
	CHECK(!twl4030_wdt_stop(&t.wdt), "an error, so the core would complain");
	CHECK(HW_RUNNING, "the core will not feed it");
	CHECK(reg == 31, "only %d s until the core feeds it", reg);

	setup("stop, I2C error in the write", false, false, 30);
	fail_after = 1;
	CHECK(twl4030_wdt_stop(&t.wdt) == -5, "no error");
	setup("stop, I2C error in the read", false, false, 30);
	fail_after = 2;
	CHECK(twl4030_wdt_stop(&t.wdt) == -5, "no error");

	setup("TWL4030, suspend while active", true, true, 30);
	CHECK(!twl4030_wdt_suspend(&dev) && !twl4030_wdt_suspend_late(&dev), "failed");
	CHECK(!reg && !limit, "reg %d, limit %u", reg, limit);
	CHECK(!twl4030_wdt_resume(&dev) && reg == 31, "not started again");

	/* The core marks a started watchdog as running, that says nothing */
	setup("TWL4030, suspend, HW_RUNNING set by the core", true, true, 30);
	set_bit(WDOG_HW_RUNNING, &t.wdt.status);
	twl4030_wdt_suspend(&dev);
	twl4030_wdt_suspend_late(&dev);
	CHECK(!reg && !limit, "started in suspend");

	setup("TWL4030, suspend while stopped", true, false, 30);
	twl4030_wdt_stop(&t.wdt);
	twl4030_wdt_suspend(&dev);
	twl4030_wdt_suspend_late(&dev);
	twl4030_wdt_resume(&dev);
	CHECK(!reg && !limit, "started");

	for (int active = 0; active < 2; active++) {
		setup(active ? "TWL5031, suspend while active" : "TWL5031, suspend while closed", false, active, 5);
		if (!active)
			twl4030_wdt_stop(&t.wdt);
		CHECK(!twl4030_wdt_suspend(&dev), "failed");
		for (int i = 0; i < 3; i++) {
			reg = 4;
			limit = 0;
			CHECK(!twl4030_wdt_suspend_late(&dev), "failed");
			CHECK(reg == 31, "fed with %d, not the longest time, before sleep %d", reg, i);
			CHECK(limit && limit + 5 <= (unsigned int)reg, "sleep of %u s", limit);
		}
		reg = 4;
		CHECK(!twl4030_wdt_resume(&dev) && reg == 6, "reg %d after resume", reg);
	}

	setup("TWL5031, feeding fails", false, true, 30);
	twl4030_wdt_suspend(&dev);
	fail_after = 1;
	CHECK(twl4030_wdt_suspend_late(&dev) == -5, "would sleep without feeding");

	if (!bad)
		puts("twl4030_wdt: ok");
	return bad;
}
