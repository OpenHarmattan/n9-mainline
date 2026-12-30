/* Host test of the suspend and resume code in musb's omap2430.c, see scripts/test_musb_resume.py */
#include <stdbool.h>
#include <stdio.h>

typedef unsigned int u32;
struct phy { int on; };
struct musb { void *mregs; struct phy *phy; struct { u32 otg_interfsel; } context; };
struct omap2430_glue { struct musb *musb; unsigned is_runtime_suspended:1, needs_resume:1, phy_suspended:1, needs_wait:1; };
struct device { struct omap2430_glue *glue; };

#define OTG_INTERFSEL	0
#define glue_to_musb(g)	((g)->musb)

static int bad, waits;
static const char *name;
static struct phy phy;
static struct musb musb = { .phy = &phy };

#define CHECK(c, ...) do { if (!(c)) { bad = 1; printf("FAIL %s, line %d: ", name, __LINE__); printf(__VA_ARGS__); puts(""); } } while (0)

static void *dev_get_drvdata(struct device *dev) { return dev->glue; }
static u32 musb_readl(void *r, int o) { (void)r; return o; }
static void musb_writel(void *r, int o, u32 v) { (void)r; (void)o; (void)v; }
static void omap2430_low_level_exit(struct musb *m) { (void)m; }
static void omap2430_low_level_init(struct musb *m) { (void)m; }
static int phy_init(struct phy *p) { (void)p; return 0; }
static int phy_exit(struct phy *p) { (void)p; return 0; }
static int phy_power_on(struct phy *p) { p->on++; return 0; }
static int phy_power_off(struct phy *p) { p->on--; return 0; }

static void usleep_range(int a, int b)
{
	CHECK(a == 200000 && b == 250000, "another time");
	CHECK(phy.on == 1, "waits for a PHY that is off");
	waits++;
}

#include "musb-resume-extract.h"

int main(void)
{
	struct omap2430_glue glue = { .musb = &musb };
	struct device dev = { &glue };
	int rounds;

	name = "runtime PM";
	phy.on = 1;
	omap2430_runtime_suspend(&dev);
	CHECK(!phy.on, "PHY on");
	omap2430_runtime_resume(&dev);
	CHECK(phy.on == 1 && waits == 1, "PHY %d, %d waits", phy.on, waits);

	for (rounds = 1; rounds < 4; rounds++) {
		name = "system suspend, USB in use";
		waits = 0;
		omap2430_suspend(&dev);
		for (int i = 0; i < rounds; i++) {
			omap2430_suspend_late(&dev);
			CHECK(glue.is_runtime_suspended, "not suspended in round %d", i);
			omap2430_resume_early(&dev);
			CHECK(!waits, "waits in the early resume");
		}
		omap2430_resume(&dev);
		CHECK(waits == 1 && phy.on == 1 && !glue.is_runtime_suspended, "%d waits, PHY %d", waits, phy.on);
	}

	name = "system suspend, USB runtime suspended";
	omap2430_runtime_suspend(&dev);
	phy.on = 1;	/* omap2430_suspend() turns it off once more: not the point here */
	waits = 0;
	omap2430_suspend(&dev);
	omap2430_suspend_late(&dev);
	omap2430_resume_early(&dev);
	omap2430_resume(&dev);
	CHECK(!waits && glue.is_runtime_suspended, "%d waits", waits);
	if (!bad)
		puts("musb omap2430 resume: ok");
	return bad;
}
