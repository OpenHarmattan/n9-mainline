/* Host test of the kernel's gpio-pads-3xxx.h, see scripts/test_gpio_pads.py */
#include <stdint.h>
#include <stdio.h>
#include <string.h>

typedef uint8_t u8;
typedef uint16_t u16;
#define ARRAY_SIZE(a) (sizeof(a) / sizeof((a)[0]))
#include "gpio-pads-3xxx.h"

static int bad;

static void expect(int gpio, int n, u16 a, u16 b)
{
	u16 p[2] = { 0, 0 };
	int got = omap3_gpio_pads(gpio, p);

	if (got != n || (n > 0 && p[0] != a) || (n > 1 && p[1] != b)) {
		printf("FAIL: gpio %d: %d pads %#x %#x, wanted %d %#x %#x\n", gpio, got, p[0], p[1], n, a, b);
		bad = 1;
	}
}

int main(void)
{
	static int owner[0x1000];
	int gpio, i, n;
	u16 p[2];

	expect(34, 1, 0x7a, 0);
	expect(43, 1, 0x8c, 0);
	expect(44, 1, 0x9e, 0);
	expect(60, 1, 0xc6, 0);
	expect(63, 1, 0xce, 0);
	expect(92, 1, 0x108, 0);
	expect(32, 1, 0x238, 0);
	expect(126, 2, 0x132, 0xa56);
	expect(120, 2, 0x144, 0x1a2);
	expect(182, 1, 0x1de, 0);
	expect(187, 1, 0x23a, 0);
	expect(0, 0, 0, 0);
	expect(31, 0, 0, 0);
	expect(33, 0, 0, 0);
	expect(192, 0, 0, 0);

	for (gpio = 32; gpio < 192; gpio++) {
		n = omap3_gpio_pads(gpio, p);
		for (i = 0; i < n; i++) {
			if (owner[p[i]]) {
				printf("FAIL: pad %#x belongs to gpio %d and %d\n", p[i], owner[p[i]], gpio);
				bad = 1;
			}
			owner[p[i]] = gpio;
		}
	}
	puts(bad ? "FAILED" : "ok");
	return bad;
}
