# N9: feed the TWL5031's watchdog in suspend

**Approved by the owner on 2026-12-30.** Built as v75 to v78; what differs from this text is in [power.md](../../hardware/power.md). Follows [CORE OFF in suspend](2026-12-30-n9-suspend-off-design.md), whose last step (sleeps of 2 and 5 minutes) failed. Findings: [power.md](../../hardware/power.md).

**Why.** The watchdog in the TWL5031 cannot be stopped: it ignores the write of 0 and resets the phone at most 31 s after it was last fed. So no suspend can last longer, to retention or OFF, whatever the kernel says.

**Goal.** Suspend lasts as long as nothing wakes the phone, for less than 0.5 mA more on average.

**Not goals.** The missing 2 mA to the goal of 5, automatic suspend, OFF on by default. Turning the watchdog off with Nokia's R&D flags is not considered: it writes to the phone's flash.

**It fails if** the phone still resets, a wake-up by alarm, key or cable gets lost, or the short wake-ups cost more than they may.

## Approach

**A, picked: wake up every 25 s, feed, sleep on.** The kernel has a hook for this, `suspend_again` in `platform_suspend_ops`: after a wake-up only the late phases of the drivers run, not the full resume, so the screen, USB and the programs stay off.

1. `twl4030_wdt` reads the register back after writing 0. If it still counts, the watchdog is marked as running, so the kernel feeds it while no program does. This is what Maemo Leste's patch 0021 (Sebastian Matkovich) does; our own code, credited. It also covers the time before Debian opens the watchdog.
2. In that case the driver also feeds it in its `suspend_late`, which runs again before every sleep, and asks the OMAP3 suspend code to sleep at most 25 s at a time. 6 s stay as a margin.
3. The OMAP3 code sets GPTIMER1 (32 kHz, always on, already wakes the SoC from CORE OFF in idle) before the sleep. `suspend_again` says yes only if this timer was the one that fired and no other wake-up came.
4. `omap2430` (USB) waits 200 ms in its early resume for a PHY that is still off then. The wait moves to after the PHY is on.

Other boards change only by point 4; points 2 and 3 need a watchdog that cannot be stopped.

**B: a full resume every 25 s.** No kernel hook, but the whole wake-up takes about 0.4 s and needs a program that suspends again. Rejected: several mA.

**C: feed it inside the sleep code, with interrupts off.** Shortest wake-up, but it needs a second I2C driver just for this. Only if A costs too much.

## Cost, estimated

Measured with `pm_test` `core`, cable in, twice: the late phases take about 6 ms down, 3 ms up, and 250 ms in the early resume, 240 of them the USB driver. At 145 mA (the gauge's reading in a resume):

| | Awake for each feeding | Average at 25 s |
|---|---|---|
| USB driver as it is | about 260 ms | about 1.5 mA |
| with point 4 | about 20 ms | about 0.2 mA, with 2 mAs for the way in and out of OFF |

## Risks

- **A lost wake-up.** An alarm or key press during the 20 ms awake is handled by its driver, and the phone could then sleep on. The code must compare the kernel's count of wake-up events before each new sleep, with interrupts off, and wake up fully if it changed. This is the part to review most carefully.
- **OFF entered many times in one suspend.** `suspend_off_budget` (LOCAL) must allow that; today's tests use 1.
- **No loss of safety.** The watchdog now guards long sleeps too: a phone that hangs resets within 31 s, and with the cable out is then off until the alarm.

## Steps

On the PC: the patches with PC tests where possible (the decision to sleep on, the counter's read-back), one independent review. Then v75 in rescue, the eMMC unbound, checksums, the waiter running:

1. Cable in, no owner needed: awake with both watchdogs closed for 40 s, `pm_test` `core` for 45 s, dry run, length of the late phases again.
2. Cable out: `off 3`; a sleep of 60 s (2 feedings), then `long 120` and `long 300` with the gauge read before and after.
3. Cable out: the key and the cable, each at a random moment of a sleep of 2 minutes.
4. An alarm set to fall on the feeding, 10 times over, with the cable in if the timing allows it, else out.
5. One boot in Debian with OFF disabled: Wi-Fi, Bluetooth, charging, sound, `reboot`.

## Accepted when

- 2 and 5 minutes asleep without a reset, checksum right, no new kernel warning.
- Alarm, key and cable wake the phone also in a long sleep, and no alarm on the feeding is lost.
- The late phases take 30 ms or less in total.
