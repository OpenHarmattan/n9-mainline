# N9: CORE OFF in suspend

**Approved by the owner on 2026-12-30, not built yet.** Plan: [2026-12-30-n9-suspend-off.md](../plans/2026-12-30-n9-suspend-off.md). Read from the v66 tree and the logs of 2026-12-30.

**Why.** CORE OFF works since the `sys_nirq` fix, but in idle the sleeps are too short for it: one costs about 1.5 to 2.2 mAs and pays only from about 0.4 to 0.6 s on (estimate). In sleeps of 5 s the phone drew 5 mA, against 9 mA in idle with OFF mode and no CORE OFF, and 12 to 13 without OFF mode. Suspend (`echo mem >/sys/power/state`) freezes the programs and stops the timers, so its sleeps are long.

**Goal.** Suspend reaches CORE OFF with the OFF signal connected, wakes by RTC alarm, power key and USB plug, and draws 5 mA or less. Off by default.

**Not goals.** Automatic suspend, `freeze`, wake-up by a call or SMS (needs the modem link, later), Debian (its own step, after rescue).

**It fails if** the phone sleeps and cannot be woken, RAM is corrupted, or the supplies stay in a wrong state after waking.

## What stands in the way now

1. **The kernel refuses it.** `omap3_pm_off_mode_enable()` sets every domain's suspend state to retention, with the comment "Suspend to OFF is not tested on the Nokia N9".
2. **The checks for CORE OFF run only in idle.** `omap3_core_off_allowed()` (DPLL3 may stop, advisory 1.84; DSS and USBHOST can go OFF) is not asked in suspend. Without it CORE could go OFF with DPLL3 locked.
3. **Both watchdogs stop in suspend.** `omap_wdt` and `twl4030_wdt` switch themselves off. In all tests so far they were the safety net; here a wake-up that fails would leave the phone asleep, with a battery that cannot be removed. **This is the main risk.**
4. **Wake-up sources.** The RTC and the USB detection are set up as wake-up sources. The power key's driver supports it, but it is a module that rescue does not load. The volume keys' driver has no wake-up support.

Suspend itself, also to retention, has not been tested on this phone in the records I found.

## Approach

- **A, picked: the idle path's rules in suspend too.** Before the sleep, `omap3_pm_suspend()` asks `omap3_core_off_allowed()`. If the answer is no, CORE goes to retention and the log says so. OFF only with `enable_off_mode` 1 and a separate test switch for suspend, 0 at boot.
- B: write OFF to the `pm_debug/*/suspend` files by hand. Less code, but without the check of point 2. Rejected.

**Safety net for the tests:** a test switch (LOCAL patch, not for upstream) keeps the SoC's watchdog running in suspend. `ti-sysc` must then leave its clock on too, or it stops counting (found while planning). It is fed right before the sleep and has 30 s, so test sleeps last 20 s at most. To check first, with the cable in: that this watchdog really resets the phone from suspend. If it does not, stop and think again before any OFF.

## Steps, each with the owner's OK

Rescue image, eMMC unbound, checksums of 4 MB, `wait-nolo.sh` running, battery above 50 %.

1. **Dry run, cable in:** the kernel's `pm_test` levels from `freezer` to `core`. They suspend the drivers and come back after 5 s, without sleeping.
2. **Suspend to retention,** cable out, RTC alarm after 10 s, 3 times. Then the watchdog check: no alarm, the phone must reset by itself.
3. **Suspend to CORE OFF with `sys_off_mode` parked,** once, then 3 times.
4. **The same with `sys_off_mode` connected,** once, then 10 times. Current read right after each wake-up.
5. **Wake-up** by power key and USB plug, one each, with the watchdog as the net.
6. **Longer sleeps** (some minutes) with the watchdog off, as in real use. Only after 1 to 5 passed, and only with the owner's separate OK.

## Accepted when

- At least 20 suspends to CORE OFF: CORE's previous state reads OFF, no wrong checksum, no failed secure RAM save, no new kernel error.
- RTC, power key and USB plug each wake the phone.
- 5 mA or less in the sleep, against suspend to retention in the same boot.
- `reboot` afterwards comes back normally.

## Questions for the owner, answered on 2026-12-30

**1: yes, but only as the last step, after the watchdog and all wake-ups are proven. 2: only the power key.**

1. Is a sleep without a watchdog (step 6) acceptable at all? Real suspend works that way in mainline. The alternative is to keep the watchdog and wake up regularly to feed it.
2. Should the volume keys wake the phone too, or only the power key?
