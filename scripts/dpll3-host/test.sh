#!/bin/sh
# Host test of omap3_sdrc_rfr_half(), taken from the kernel tree. Run: scripts/dpll3-host/test.sh
set -eu
cd "$(dirname "$0")/../.."
H=external/linux/arch/arm/mach-omap2/sdrc.h
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
sed -n '/^#define SDRC_RFR_AR/p; /^static inline u32 omap3_sdrc_rfr_half/,/^}/p' $H >"$T/f.h"
[ -s "$T/f.h" ] || { echo "FAIL: omap3_sdrc_rfr_half() not in $H"; exit 1; }
cat >"$T/t.c" <<'C'
#include <stdint.h>
#include <stdio.h>
typedef uint32_t u32;
#include "f.h"
static int bad;
#define CHECK(c) do { if (!(c)) { printf("FAIL: %s\n", #c); bad = 1; } } while (0)
int main(void)
{
	u32 r = omap3_sdrc_rfr_half(0x5b701);	/* N9 at 195.2 MHz; Nokia has 0x2c701 at 97.6 */

	CHECK((r >> 8) <= 0x2c7 && (r >> 8) >= 0x2c7 * 95 / 100);
	CHECK((r & 0xff) == 0x01);
	CHECK(omap3_sdrc_rfr_half(0) == 0);		/* chip select not in use */
	CHECK(omap3_sdrc_rfr_half(0x5b700) == 0);	/* no autorefresh */
	for (u32 a = SDRC_RFR_ARCV_MIN; a < 0x10000; a++) {		/* never a longer period than before */
		u32 h = omap3_sdrc_rfr_half(a << 8 | 1) >> 8;
		if (2 * (h + 50) > a + 50 || !h) { printf("FAIL: ARCV %u -> %u\n", a, h); return 1; }
	}
	puts(bad ? "FAILED" : "ok");
	return bad;
}
C
cc -Wall -Werror -o "$T/t" "$T/t.c" && "$T/t"
