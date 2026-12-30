/* Host test of the kernel's idle-policy-3xxx.h, see scripts/test_idle_policy.py */
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>

typedef uint8_t u8;
/* As in the kernel's powerdomain.h: a lower number is a deeper state */
#define PWRDM_POWER_OFF	0x0
#define PWRDM_POWER_RET	0x1
#define PWRDM_POWER_ON	0x3
#include "idle-policy-3xxx.h"

#define OFF	PWRDM_POWER_OFF
#define RET	PWRDM_POWER_RET
#define ON	PWRDM_POWER_ON

static int bad;

static void expect(struct omap3_idle_want in, bool off_mode, bool core_off_ok, struct omap3_idle_want want)
{
	struct omap3_idle_want got = omap3_idle_limit(in, off_mode, core_off_ok);

	if (got.mpu != want.mpu || got.core != want.core || got.per != want.per) {
		printf("FAIL: %d/%d/%d off_mode %d core_off_ok %d: got %d/%d/%d, wanted %d/%d/%d\n",
		       in.mpu, in.core, in.per, off_mode, core_off_ok,
		       got.mpu, got.core, got.per, want.mpu, want.core, want.per);
		bad = 1;
	}
}

#define S(m, c, p) ((struct omap3_idle_want){ .mpu = m, .core = c, .per = p })

int main(void)
{
	int i, flags;

	expect(S(OFF, OFF, OFF), false, false, S(RET, RET, RET));
	expect(S(OFF, OFF, OFF), false, true, S(RET, RET, RET));
	expect(S(OFF, OFF, OFF), true, false, S(OFF, RET, RET));
	expect(S(OFF, OFF, OFF), true, true, S(OFF, OFF, OFF));
	/* PER goes OFF only together with CORE */
	expect(S(OFF, RET, OFF), true, true, S(OFF, RET, RET));
	expect(S(OFF, ON, OFF), true, true, S(OFF, ON, RET));
	/* Suspend: OFF is asked for everywhere, and retention is never changed */
	expect(S(OFF, OFF, OFF), true, false, S(OFF, RET, RET));
	for (flags = 0; flags < 4; flags++)
		expect(S(RET, RET, RET), flags & 1, flags & 2, S(RET, RET, RET));

	for (flags = 0; flags < 4; flags++) {
		bool off_mode = flags & 1, core_off_ok = flags & 2;

		expect(S(ON, ON, RET), off_mode, core_off_ok, S(ON, ON, RET));

		for (i = 0; i < 64; i++) {
			struct omap3_idle_want in = S(i & 3, i >> 2 & 3, i >> 4);
			struct omap3_idle_want out = omap3_idle_limit(in, off_mode, core_off_ok);

			if (out.mpu < in.mpu || out.core < in.core || out.per < in.per) {
				printf("FAIL: %d/%d/%d flags %d got deeper: %d/%d/%d\n",
				       in.mpu, in.core, in.per, flags, out.mpu, out.core, out.per);
				bad = 1;
			}
			if ((!off_mode && (out.mpu == OFF || out.core == OFF)) ||
			    (!core_off_ok && out.core == OFF) ||
			    (out.per == OFF && out.core != OFF)) {
				printf("FAIL: %d/%d/%d flags %d: OFF not allowed in %d/%d/%d\n",
				       in.mpu, in.core, in.per, flags, out.mpu, out.core, out.per);
				bad = 1;
			}
		}
	}
	puts(bad ? "FAILED" : "ok");
	return bad;
}
