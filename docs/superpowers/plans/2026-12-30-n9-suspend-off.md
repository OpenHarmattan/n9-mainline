# N9 CORE OFF in suspend: implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Suspend reaches CORE OFF with the OFF signal connected, wakes by RTC alarm, power key and USB plug, and draws 5 mA or less. Off by default.

**Architecture:** `omap3_pm_suspend()` picks its target states with the rules that idle already uses (`omap3_core_off_allowed()`, `omap3_idle_limit()`). A `LOCAL` counter allows a number of suspends to OFF, and a second `LOCAL` patch keeps the SoC's watchdog counting in suspend as the safety net. One script runs every phone test.

**Tech stack:** Linux 7.4 (C), POSIX `sh`, host tests in C and Python.

**Spec:** `docs/superpowers/specs/2026-12-30-n9-suspend-off-design.md` (approved 2026-12-30)

## Global constraints

- RAM boot only, rescue image, eMMC unbound, checksums of 4 MB, `wait-nolo.sh` running, battery above 50 %, the owner present. Each phone step needs the owner's OK, and Task 6 a separate one.
- `enable_off_mode`, `core_off_budget`, `suspend_off_budget` and `wdt_in_suspend` are 0 at boot; nothing sets them by itself.
- The watchdog has 30 s: until Task 6 no sleep is longer than 20 s.
- One wrong checksum, one unexplained reset or one missed wake-up: stop, and find the cause before any other suspend.
- Compare currents only within one boot. Never switch the cpuidle governor. Never run the reference kernel with OFF mode.
- Only the power key, RTC and USB wake the phone; the volume keys stay as they are (owner).
- No `Signed-off-by`. `checkpatch` clean. `LOCAL` patches stay last. Image and modules kept as v67.

## Review focus

- **The watchdog's clock.** `sysc_noirq_suspend()` in `ti-sysc` turns off the clocks of every module still in use, so a watchdog left on by its driver alone would silently stop counting (Task 2; proven on the phone in Task 4, before any OFF).
- CORE OFF refused in suspend: PER must not go OFF alone, and the result must be judged against the states really asked for (Task 1).
- A suspend that is aborted, by a driver or a wake-up already pending: switches, watchdog and next power states must be as before (Tasks 1, 2, 4).
- An RTC alarm that is not armed or already past: the script must refuse to sleep, except in the watchdog test (Task 3).
- A reset loses `/tmp`: each step must be in `/dev/kmsg` before the sleep, so that pstore shows which one it was (Task 3).

---

### Task 1: The idle rules in suspend (PC)

**Files:** modify `arch/arm/mach-omap2/pm34xx.c`, `pm.h`, `pm-debug.c`, `cpuidle34xx.c` in `external/linux`, branch `n9-v67` from `n9-v66`; test `scripts/off-host/idle_policy_test.c`

**Interfaces:**
- Consumes: `omap3_idle_limit(struct omap3_idle_want want, bool off_mode, bool core_off_ok)`, `bool omap3_core_off_allowed(void)`.
- Produces: `u32 omap3_suspend_off_budget`, in debugfs as `pm_debug/suspend_off_budget`; the kernel message `PM: suspend: CORE OFF refused, using retention`.

- [x] **Step 1:** Add the suspend cases to `idle_policy_test.c`: `S(OFF, OFF, OFF)` with `off_mode` true and `core_off_ok` false gives `S(OFF, RET, RET)`, and `S(RET, RET, RET)` stays as it is with all four flag combinations. Run `python3 -I scripts/test_idle_policy.py`: `ok`. The rule itself does not change, so this pins it for its second user.
- [x] **Step 2:** Upstream-style patch "ARM: OMAP3: PM: Check in suspend too if CORE may go OFF". In `omap3_pm_suspend()`: keep the target of each domain in a new field `target` of `struct power_state`, set from `next_state`; program all targets, then call `omap3_core_off_allowed()`, because it reads the next states of DSS and USBHOST. If CORE's target is OFF and the answer is no, pass MPU, CORE and PER through `omap3_idle_limit()`, program the changed targets again and print the message above. The loop at `restore:` compares with `target`, not `next_state`.
- [x] **Step 3:** Move the budget out of `omap3_core_off_allowed()` in the LOCAL patch: `omap3_enter_idle_bm()` checks `omap3_core_off_budget`, `omap3_pm_suspend()` checks `omap3_suspend_off_budget`. `omap_sram_idle(rcuidle)` takes one from the idle budget if `rcuidle` is true, else from the suspend budget. With a suspend budget of 0 every target is retention, as today.
- [x] **Step 4:** In the same LOCAL patch remove the line that forces `next_state` back to retention in `omap3_pm_off_mode_enable()`. `pm_debug/*/suspend` still refuses OFF. Correct the commit message, which says that suspend keeps using retention.
- [x] **Step 5:** Build with `scripts/dev.sh scripts/build-kernel.sh`: no new warnings. `scripts/checkpatch.pl` is clean on each new or changed patch.

### Task 2: The watchdog as safety net, power key in rescue (PC)

**Files:** modify `drivers/bus/ti-sysc.c`, `include/linux/platform_data/ti-sysc.h`, `drivers/watchdog/omap_wdt.c`, `kernel/n9.config`

**Interfaces:**
- Produces: `/sys/module/ti_sysc/parameters/wdt_in_suspend` (bool, 0644, 0 at boot), exported as `bool ti_sysc_wdt_in_suspend`.

- [x] **Step 1:** LOCAL patch "LOCAL: watchdog: omap_wdt: Keep it running in suspend for tests". With the switch on, `omap_wdt_suspend()` calls `omap_wdt_reload()` and does not disable it or drop the runtime PM count, and `omap_wdt_resume()` only reloads. `sysc_noirq_suspend()` returns 0 before `needs_resume` is set for the module at 0x48314000. Both callbacks must act on the value read at suspend, so that a change in between cannot unbalance the runtime PM count.
- [x] **Step 2:** `twl4030_wdt` stays off in suspend: one net is enough, and it is not reached without I2C.
- [x] **Step 3:** `CONFIG_INPUT_TWL4030_PWRBUTTON=y`, as rescue loads no modules. `CONFIG_WATCHDOG_SYSFS=y`, so that the script can see that the watchdog runs. Its interrupt comes through the TWL's, which is already set to wake the system.
- [x] **Step 4:** Build, `checkpatch`, keep `build/zImage-n9-v67`, `-rescue` and `build/modules-v67`. Export the patches with the LOCAL ones last. All PC tests pass, commit.

### Task 3: The test script (PC)

**Files:** create `scripts/suspend-test.sh`, `scripts/test_suspend_test.py` (fake phone as in `test_power_log.py`)

**Interfaces:**
- Produces: `scripts/suspend-test.sh dry | ret N | wdt ret | wdt off | off N [--parked] | key | usb | long SECONDS | fetch`. The phone part runs detached from `/tmp/suspend.sh` and logs to `/tmp/suspend.log`; `fetch` saves log, `dmesg` and pstore to `build/hw/suspend-DATE/`.

- [x] **Step 1:** Write the failing tests in `test_suspend_test.py`:
  - `test_refuses_mounted_emmc`, `test_refuses_low_battery` (50 % refused, 51 % accepted): no write to `/sys/power/state`.
  - `test_refuses_without_alarm`: the alarm reads back empty, no sleep; `wdt` sleeps without one.
  - `test_refuses_dead_watchdog`: `wdt_in_suspend` is missing or reads back `N`, no sleep in any mode but `dry` and `long`.
  - `test_sleep_limit`: no alarm later than 20 s but in `long`.
  - `test_wrong_checksum_stops`: no second sleep after a wrong checksum.
  - `test_switches_off_at_the_end`: both budgets, `enable_off_mode` and `wdt_in_suspend` are 0 after a normal end, a cable that comes back early and an error.
  - `test_kmsg_first`: the line `suspend-test: MODE k/N` is written before each sleep.
- [x] **Step 2:** Run `python3 -I scripts/test_suspend_test.py`: it fails, as there is no script.
- [x] **Step 3:** Write the script. For each sleep it records: `/sys/power/pm_wakeup_irq`, RTC time before and after, the OFF and RET counts of MPU, CORE and PER from `pm_debug/count`, `secure_ram_saves` and `_fails`, `current_now` right after the wake-up and 2 s later, the checksum, and new kernel messages. It sets `printk`'s `console_suspend` to N. `--parked` sets the low half of 0x48002a18 to 0x011f and checks it after each wake-up; without it the pad must read 0x0100. `dry` writes each of `freezer devices platform processors core` to `/sys/power/pm_test`, then `none`.
- [x] **Step 4:** Tests pass, ShellCheck is clean, commit.

### Changes after the review of tasks 1 to 3 (2026-12-30)

- **GPIO outputs in suspend** (new patch 0123): the pads held none of them there, as the banks' clocks were off, PER could go OFF before the hold, and the
  levels came back late. The clocks now stay on until the end of suspend and the levels are restored first. `scripts/test_gpio_pads.py` covers hold and restore.
- **Backup alarm:** `wdt` sleeps have an RTC alarm after 45 s, `key` and `usb` after 20 s. So until Task 6 no sleep depends on one way back alone.
- `dry` runs with the watchdog on. The script checks the net before each sleep, stops on an early wake-up, and `wdt` never ends in DONE.

### Task 4: Suspend to retention on the phone

- [x] **Step 1:** Boot v67 rescue (done with v67, then v72): no new warnings against v66, all switches at 0, power key gives `KEY_POWER`.
- [x] **Step 2, cable in:** `dry` (passed on v72, 3 of 3). Pass: all five levels return 0, USB network and display work afterwards, checksum right.
- [x] **Step 3, cable out (passed on v72):** `ret 3`, alarm after 10 s. Pass: woken by the RTC each time, CORE's RET count rises, no "didn't enter target state".
- [x] **Step 4:** `ret 1 --cable`. If it passes, `wdt ret --cable`, else `wdt ret` with the cable out, as CORE may stay ON with it. Pass: the phone resets by itself 25 to 40 s after the flash, seen and timed by the owner. NOLO may skip its USB mode and start Harmattan (seen on v58d), so the waiter and pstore are a bonus. **If the alarm wakes it instead, stop: no OFF test without this net.**
  - **2026-12-30, v72:** cable in 27 s, pass. Cable out **failed**: the reset came only with the alarm (`--late`: 92 s). v73 keeps the TWL's watchdog running as well. The same on v73 (93 s). Explained: without a cable the phone stays off after the reset until the alarm starts it (`build/wdt-awake.sh`). **New criterion with the cable out: the phone reboots at all = pass; FAIL in the log, still the same boot = no watchdog.**
- [x] **Step 5:** Docs, commit.

### Task 5: Suspend to CORE OFF on the phone

- [x] **Step 1:** `off 1 --parked`, then `off 3 --parked`. Pass for each sleep here and below: CORE's OFF count rises by one, checksum right, no failed secure RAM save, no new kernel error.
- [x] **Step 2:** `wdt off`, parked. Pass as in Task 4, step 4: retention does not prove that the watchdog also resets the phone out of OFF.
- [x] **Step 3:** `off 1` with `sys_off_mode` connected, then `wdt off --connected`, as the supplies are cut there and the reset has to bring them back. Then `off 15`.
- [x] **Step 4:** `key`, then `usb`: one sleep each. Pass: awake within 2 s of the key or plug, before the alarm at 20 s.
- [x] **Step 5:** (done with `ret 8` and `off 15`: 12 and 7 mA, **goal not met**) In one boot `ret 3` and `off 3`, both with the DPLL3 stop on. Pass: 5 mA or less in OFF; write down both.
- [x] **Step 6:** `reboot`: comes back normally. Docs, commit. **Report to the owner and ask for Task 6.**

### Task 6: Longer sleeps without the watchdog (separate OK)

- [ ] **Step 1:** (**failed 2026-12-30:** the TWL5031's watchdog cannot be stopped, reset after 30 s; needs a kernel change) `long 120`, then `long 300`: alarm set, `wdt_in_suspend` 0. Tell the owner first that nothing resets the phone if it does not wake, and that key and USB are then the only ways back.
- [ ] **Step 2:** Count: at least 20 suspends to CORE OFF in Tasks 5 and 6 without an error. If fewer, repeat Task 5, step 3.
- [ ] **Step 3:** `docs/hardware/power.md`, `docs/HANDOFF.md`, `docs/decisions.md`, commit. The owner decides about the merge.

## Not in this plan

- Automatic suspend, `freeze`, wake-up by calls or SMS, volume keys, Debian, and turning OFF on by default.
