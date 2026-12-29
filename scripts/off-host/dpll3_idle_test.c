/*
 * Host test of the kernel's dpll3-idle.c, see scripts/test_dpll3_idle.py. The kernel file is included as it is; the
 * registers and the calls it makes are below. All that changes the hardware is logged in order.
 */
#include <stdarg.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>

typedef uint32_t u32;
typedef uint16_t u16;
typedef int16_t s16;
typedef unsigned long ulong;
#define BIT(n)			(1U << (n))
#define __ffs(x)		((unsigned long)__builtin_ctz(x))
#define __init
#define module_param(n, t, p)	extern int unused_##n
#define MODULE_PARM_DESC(n, d)	extern int unused_desc_##n
#define pr_info(...)		do { if (0) printf(__VA_ARGS__); } while (0)
#define IS_ERR(p)		(!(p))

enum { CORE_MOD, PLL_MOD, OMAP3430ES2_SGX_MOD, OMAP3430_DSS_MOD, OMAP3430_CAM_MOD, OMAP3430_IVA2_MOD,
	OMAP3430ES2_USBHOST_MOD, OMAP3430_PER_MOD, OMAP3430_GR_MOD, MODS };
enum { CM_FCLKEN, CM_FCLKEN1 = CM_FCLKEN, OMAP3430ES2_CM_FCLKEN3, CM_ICLKEN1, CM_CLKSEL1, CM_AUTOIDLE, CM_IDLEST,
	OMAP3_PRM_VC_CMD_VAL_1_OFFSET, REGS };
#define OMAP3430_EN_HSOTGUSB_MASK	(1 << 4)
#define OMAP3430_EN_MCBSP2_MASK		(1 << 0)
#define OMAP3430_EN_MCBSP3_MASK		(1 << 1)
#define OMAP3430_EN_MCBSP4_MASK		(1 << 2)
#define SDRC_RFR_CTRL_0		0xa4
#define SDRC_RFR_CTRL_1		0xd4
#define MIN_SDRC_DLL_LOCK_FREQ	83000000

#define FULL	0x5b701		/* the N9's at 195.2 MHz */
static u32 cm[MODS][REGS], vc_cmd, vp2_config, rfr[2];
static char log_[1024];

static void logf_(const char *f, ...)
{
	va_list a;
	size_t n = strlen(log_);

	va_start(a, f);
	vsnprintf(log_ + n, sizeof(log_) - n, f, a);
	va_end(a);
}

static int polls_to_lock;	/* reads of CM_IDLEST_CKGEN until DPLL3 is locked */
#define cpu_relax()	do { } while (0)
static u32 omap2_cm_read_mod_reg(s16 mod, u16 reg)
{
	if (mod == PLL_MOD && reg == CM_IDLEST) {
		if (!polls_to_lock)
			return 0x21;
		polls_to_lock--;
		return 0x20;
	}
	return cm[mod][reg];
}
static u32 omap2_prm_read_mod_reg(s16 mod, u16 reg)
{
	(void)mod;
	return reg == OMAP3_PRM_VC_CMD_VAL_1_OFFSET ? vc_cmd : vp2_config;
}
static u32 omap2_cm_rmw_mod_reg_bits(u32 mask, u32 bits, s16 mod, s16 reg)
{
	cm[mod][reg] = (cm[mod][reg] & ~mask) | bits;
	logf_("auto=%u;", cm[PLL_MOD][CM_AUTOIDLE] & 7);
	return cm[mod][reg];
}
static u32 sdrc_read_reg(u16 reg) { return rfr[reg == SDRC_RFR_CTRL_1]; }
static u32 m2_routine(u32 m2, u32 rfr0, u32 loops, u32 inc, u32 rfr1)
{
	(void)loops;
	if (polls_to_lock)
		logf_("NOT LOCKED:");
	cm[PLL_MOD][CM_CLKSEL1] = (cm[PLL_MOD][CM_CLKSEL1] & 0x07ffffff) | m2 << 27;
	rfr[0] = rfr0;
	rfr[1] = rfr1;
	logf_("m2=%u,%s,inc=%u;", m2, rfr0 == FULL && rfr1 == FULL ? "full" : "low", inc);
	return 0;
}
static u32 (*_omap3_sram_core_dpll_m2)(u32, u32, u32, u32, u32) = m2_routine;
static void omap3_save_scratchpad_contents(void)
{
	logf_("scratchpad(m2=%u,auto=%u,%s);", cm[PLL_MOD][CM_CLKSEL1] >> 27, cm[PLL_MOD][CM_AUTOIDLE] & 7,
	      rfr[0] < FULL && rfr[1] < FULL ? "low" : "full");
}

struct clk { int unused; };
static struct clk sdrc_ick;
static struct clk *clk_get(void *dev, const char *name) { (void)dev; (void)name; return &sdrc_ick; }
static unsigned long clk_get_rate(struct clk *c) { (void)c; return 195200000; }
static void clk_put(struct clk *c) { (void)c; }

#include "rfr.h"	/* omap3_sdrc_rfr_half() from the kernel's sdrc.h */
#include "dpll3-idle.c"

static int bad;
#define CHECK(c) do { if (!(c)) { printf("FAIL: line %d: %s\n", __LINE__, #c); bad = 1; } } while (0)

static void expect(const char *what, const char *want)
{
	if (strcmp(log_, want)) {
		printf("FAIL: %s:\n  got    %s\n  wanted %s\n", what, log_, want);
		bad = 1;
	}
	log_[0] = 0;
}

static void reset(void)
{
	memset(cm, 0, sizeof(cm));
	cm[PLL_MOD][CM_CLKSEL1] = 1 << 27 | 0x1234;
	cm[PLL_MOD][CM_AUTOIDLE] = 1 << 3;	/* DPLL4 stays automatic */
	vc_cmd = 0x2b1e0000;
	vp2_config = 0;
	rfr[0] = rfr[1] = FULL;
	log_[0] = 0;
	polls_to_lock = 0;
	enable = false;
}

#define LOW	"m2=2,low,inc=0;"
#define EXIT	"auto=0;m2=1,full,inc=1;"

/* With one condition broken, nothing may happen */
static void broken(const char *what)
{
	bool possible = omap3_dpll3_idle_possible();
	bool entered;

	expect("possible() changes nothing", "");
	enable = true;
	entered = omap3_dpll3_idle_enter(true, true) | omap3_dpll3_idle_enter(false, false) |
		  omap3_dpll3_idle_enter(false, true);
	if (possible || entered) {
		printf("FAIL: %s: possible %d entered %d\n", what, possible, entered);
		bad = 1;
	}
	expect(what, "");
	reset();
}

int main(void)
{
	static const struct { int mod, reg; u32 val; const char *name; } busy[] = {
		{ CORE_MOD, CM_FCLKEN1, 1, "CORE clock" }, { CORE_MOD, OMAP3430ES2_CM_FCLKEN3, 1, "CORE clock 3" },
		{ CORE_MOD, CM_ICLKEN1, OMAP3430_EN_HSOTGUSB_MASK, "USB" }, { OMAP3430ES2_SGX_MOD, CM_FCLKEN, 1, "SGX" },
		{ OMAP3430_DSS_MOD, CM_FCLKEN, 1, "DSS" }, { OMAP3430_CAM_MOD, CM_FCLKEN, 1, "CAM" },
		{ OMAP3430_IVA2_MOD, CM_FCLKEN, 1, "IVA2" }, { OMAP3430ES2_USBHOST_MOD, CM_FCLKEN, 1, "USBHOST" },
		{ OMAP3430_PER_MOD, CM_FCLKEN, OMAP3430_EN_MCBSP2_MASK, "McBSP2" },
	};
	unsigned int i;

	reset();
	usable = false;
	broken("before init");
	omap3_dpll3_idle_init();
	reset();
	CHECK(usable);

	/* OFF: the ROM must find the low rate and a locked DPLL3 in the scratchpad. "enable" does not matter. */
	CHECK(omap3_dpll3_idle_possible());
	expect("possible()", "");
	CHECK(omap3_dpll3_idle_enter(true, true));
	expect("enter(true)", LOW "scratchpad(m2=2,auto=0,low);auto=1;");
	CHECK(cm[PLL_MOD][CM_AUTOIDLE] == (1 << 3 | 1));
	omap3_dpll3_idle_exit();
	expect("exit()", EXIT);
	CHECK(cm[PLL_MOD][CM_CLKSEL1] == (1 << 27 | 0x1234));

	/* Retention: as in v47 */
	CHECK(!omap3_dpll3_idle_enter(false, false));
	CHECK(!omap3_dpll3_idle_enter(false, true));
	expect("enter(false), not enabled", "");
	enable = true;
	CHECK(omap3_dpll3_idle_enter(false, false));
	expect("enter(false)", LOW "auto=1;");
	omap3_dpll3_idle_exit();
	expect("exit()", EXIT);

	/* MPU OFF, CORE in retention: the CPU comes back through the ROM, which may use the scratchpad */
	CHECK(omap3_dpll3_idle_enter(false, true));
	expect("enter(false, true)", LOW "scratchpad(m2=2,auto=0,low);auto=1;");
	/* and nothing has waited for DPLL3 yet: M2 must not change before it is locked */
	polls_to_lock = 3;
	omap3_dpll3_idle_exit();
	expect("exit() with DPLL3 not locked yet", EXIT);
	CHECK(!polls_to_lock);

	for (i = 0; i < sizeof(busy) / sizeof(busy[0]); i++) {
		reset();
		cm[busy[i].mod][busy[i].reg] |= busy[i].val;
		broken(busy[i].name);
	}
	cm[PLL_MOD][CM_CLKSEL1] = 2 << 27;
	broken("M2 not 1");
	vc_cmd = 0x2a000000;
	broken("VDD2 low");
	vp2_config = 1;
	broken("SmartReflex on");

	puts(bad ? "FAILED" : "ok");
	return bad;
}
