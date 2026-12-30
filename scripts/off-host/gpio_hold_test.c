/* Host test of omap3_gpio_pads_hold() and _restore() in pm34xx.c with simulated registers, see scripts/test_gpio_pads.py */
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>

typedef uint8_t u8;
typedef uint16_t u16;
typedef uint32_t u32;
#define __iomem
#define ARRAY_SIZE(a)		(sizeof(a) / sizeof((a)[0]))
#define BIT(n)			(1u << (n))
#define OMAP3430_PER_MOD	0x1000
#define CM_ICLKEN		0x10
#define OMAP3430_EN_GPIO2_MASK	(1 << 13)
#define ALL_BANKS		(0x1fu << 13)
#include "gpio-pads-3xxx.h"

static u8 mem[0x10000];			/* the banks; only the addresses matter */
static u32 oe[5], dataout[5], iclken;
static int bad;
static u16 pad[0x1000];

#define CHECK(c, ...) do { if (!(c)) { bad = 1; printf("FAIL line %d: ", __LINE__); printf(__VA_ARGS__); puts(""); } } while (0)

static u32 omap2_cm_read_mod_reg(int mod, u16 reg)
{
	CHECK(mod == OMAP3430_PER_MOD && reg == CM_ICLKEN, "CM register %#x", reg);
	return iclken;
}

static u32 *reg(const u8 *p)
{
	int bank = (p - mem) / 0x2000, off = (p - mem) % 0x2000;

	CHECK(iclken & (1u << (13 + bank)), "GPIO%d used without its clock", bank + 2);
	CHECK(off == 0x34 || off == 0x3c, "GPIO register %#x", off);
	return off == 0x34 ? &oe[bank] : &dataout[bank];
}

/* GPIO157 is a high output and GPIO35 a low one: they may never drive anything else */
static void drives(void)
{
	CHECK((oe[3] & BIT(29)) || (dataout[3] & BIT(29)), "GPIO157 driven low");
	CHECK((oe[0] & BIT(3)) || !(dataout[0] & BIT(3)), "GPIO35 driven high");
}

static u32 readl_relaxed(void *p) { return *reg(p); }
static void writel_relaxed(u32 v, void *p) { *reg(p) = v; drives(); }
static u16 omap_ctrl_readw(u16 o) { return pad[o]; }

static void omap_ctrl_writew(u16 v, u16 o);

#include "gpio-hold-extract.h"

#define PAD157	0x18e	/* 0x158 + 2 * (157 - 130) */
#define PAD35	0x07c

static void omap_ctrl_writew(u16 v, u16 o)
{
	pad[o] = v;
	if (v == 4 && o == PAD157)
		CHECK(!(oe[3] & BIT(29)) && (dataout[3] & BIT(29)), "pad of GPIO157 lets go too early");
}

static void setup(u32 clocks)
{
	memset(pad, 0, sizeof(pad));
	pad[PAD157] = pad[PAD35] = 0x4;
	memset(oe, 0xff, sizeof(oe));
	memset(dataout, 0, sizeof(dataout));
	oe[3] &= ~BIT(29);
	dataout[3] = BIT(29);
	oe[0] &= ~BIT(3);
	iclken = clocks;
	gpio_hold_base = mem;
}

static void restored(void)
{
	CHECK(pad[PAD157] == 4 && pad[PAD35] == 4, "pads %#x %#x", pad[PAD157], pad[PAD35]);
	CHECK(!(oe[3] & BIT(29)) && (dataout[3] & BIT(29)), "GPIO157 not driven high");
	CHECK(!(oe[0] & BIT(3)) && !(dataout[0] & BIT(3)), "GPIO35 not driven low");
}

int main(void)
{
	/* PER went OFF, and the GPIO driver restores nothing before us, as in suspend */
	setup(ALL_BANKS);
	omap3_gpio_pads_hold();
	CHECK(pad[PAD157] == 0x11f, "GPIO157 not held high: pad %#x", pad[PAD157]);
	CHECK(pad[PAD35] == 0x10f, "GPIO35 not held low: pad %#x", pad[PAD35]);
	memset(oe, 0xff, sizeof(oe));
	memset(dataout, 0, sizeof(dataout));
	omap3_gpio_pads_restore();
	restored();

	/* PER did not go OFF */
	setup(ALL_BANKS);
	omap3_gpio_pads_hold();
	omap3_gpio_pads_restore();
	restored();

	/* A bank without a clock is left alone */
	setup(ALL_BANKS & ~(1u << 13));
	omap3_gpio_pads_hold();
	CHECK(pad[PAD157] == 0x11f && pad[PAD35] == 4, "pads %#x %#x", pad[PAD157], pad[PAD35]);
	omap3_gpio_pads_restore();
	restored();

	puts(bad ? "FAILED" : "ok");
	return bad;
}
