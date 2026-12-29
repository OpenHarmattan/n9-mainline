# N9 OFF mode, stages 3 and 4: implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** MPU OFF in idle (v53), then CORE and PER OFF in the rescue system (v54), with correct RAM and a phone that always wakes or resets itself.

**Architecture:** One pure function decides how deep each idle may go; it is tested on the PC. v53 lets only MPU and NEON go OFF. v54 adds CORE and PER, using approach A of the design: `dpll3-idle.c` lowers L3 right before the WFI, the scratchpad is saved at that rate, and after the wake-up the SRAM is restored before L3 is raised. A budget limits how many CORE OFF entries may happen.

**Tech stack:** Linux 7.4 (C, ARM assembly), POSIX `sh`, host tests in C run by Python.

**Spec:** `docs/superpowers/specs/2026-12-29-n9-off-mode-design.md`

**Reference:** `external/linux_mainline_rm696` (6.18, read only), `external/rm696_mainline_port/NOTES.md` ("OFF mode", "CORE OFF"). Credit it and Nokia's 2.6.32 in each patch that follows them.

## Global constraints

- RAM boot only, rescue image, eMMC unbound for every OFF test. The owner is present; runs over about 5 minutes need their OK each time.
- `enable_off_mode` is 0 at boot and nothing sets it by itself. With it at 0, nothing changes against v52.
- `ti,twl4030-power` stays: no TWL sleep scripts in v53 or v54.
- CORE OFF never with DPLL3 locked (advisory 1.84), never with L3 at the full rate (1.85, workaround 2).
- **One wrong checksum or one unexplained reset in stage 4: stop, and go to approach B of the design.**
- Never switch the cpuidle governor (known crash, `omap3_pm_idle()`). Suspend to OFF (`pm_debug/*/suspend`) stays refused.
- No `Signed-off-by`. `checkpatch` clean. `LOCAL` patches stay last. Images and modules kept as v53 and v54.

## Review focus

- The wake-up comes before CORE is really OFF: SRAM and SDRC are intact, so the retention exit must run, not the OFF one (Task 4).
- The secure RAM save fails after L3 was already checked: that idle becomes retention, and PER must not go OFF alone (Tasks 1 and 4).
- `enable_off_mode` goes back to 0 while the phone idles: every domain returns to retention (Task 1).
- The CPU rate changes between two OFF entries: the ROM must relock DPLL1 at the new rate (Task 1).
- A hang with the cable out: the watchdog resets into Harmattan, not into our waiter, and the log may be lost (Task 6).

---

### Task 1: MPU OFF, CORE at retention

**Files:** create `arch/arm/mach-omap2/idle-policy-3xxx.h`, `scripts/off-host/idle_policy_test.c`, `scripts/test_idle_policy.py`; modify `cpuidle34xx.c`, `pm34xx.c`, `pm-debug.c`

**Produces:**
- `struct omap3_idle_want { u8 mpu, core, per; }`
- `static inline struct omap3_idle_want omap3_idle_limit(struct omap3_idle_want want, bool off_mode, bool core_off_ok)`

- [x] **Step 1:** Write the failing test. Cases, as `mpu/core/per` with `off_mode, core_off_ok`:
  - OFF/OFF/OFF, false, any → RET/RET/RET
  - OFF/OFF/OFF, true, false → OFF/RET/RET
  - OFF/OFF/OFF, true, true → unchanged
  - OFF/RET/OFF, true, true → OFF/RET/RET (PER OFF only with CORE OFF, Nokia's rule)
  - ON/ON/RET with every flag → unchanged; no state ever gets deeper than wanted (loop over all inputs)
- [x] **Step 2:** `python3 -I scripts/test_idle_policy.py` fails: header missing.
- [x] **Step 3:** Write the function. Use it in `omap3_enter_idle_bm()` for the chosen state's MPU, CORE and PER. In v53 `core_off_ok` is `false`.
- [x] **Step 4:** `omap3_pm_off_mode_enable(1)` sets OFF only for `mpu_pwrdm` and `neon_pwrdm`; all other domains stay at retention.
- [x] **Step 5:** Register the DPLL1 notifier before `omap3_save_scratchpad_contents()` in `omap3_pm_init()`: a rate change in between would leave an old rate for the ROM.
- [x] **Step 6:** Change the `LOCAL` patch: `enable_off_mode` may be written, `pwrdm_suspend_set()` still refuses OFF. Its message says so.
- [x] **Step 7:** The test passes, all other PC tests too. `checkpatch`, build, keep as v53, export, commit.

### Task 2: Test mode for MPU OFF

**Files:** modify `scripts/power-log.sh`

- [x] **Step 1:** Add mode `mpuoff [SECONDS]`: as `dpll3`, phases `ret1 mpuoff1 ret2 mpuoff2`, `enable_off_mode` 0 or 1, checksum after each phase and every 2 s inside one extra phase `mpusums`. Print a line `OFF <phase>:` with the MPU, CORE and PER counts from `pm_debug/count`, and both `secure_ram_save*` counters. An `EXIT` trap writes 0.
- [x] **Step 2:** It refuses kernels where writing 1 fails, and a mounted eMMC. Correct the header: the "never write" rule holds for kernels before v53.
- [x] **Step 3:** ShellCheck is clean. Commit.

### Task 3: v53 on the phone (owner present)

- [x] **Step 1, cable in:** no new warnings against v52. Write 1, wait 30 s, write 0. Pass: the MPU's OFF count grows, CORE's OFF count is 0, SSH still answers, a checksum is right.
- [x] **Step 2, cable in:** the same while `scaling_setspeed` or the governor's limits step through all CPU rates. Pass: as step 1.
- [x] **Step 3, cable out:** `scripts/power-log.sh mpuoff`, about 3 minutes. Pass: at least 100 MPU OFF entries, no wrong checksum, CORE OFF 0. Write down the current; no gain is required here, as DPLL3 stays locked in this state.
- [x] **Step 4:** `docs/hardware/power.md`, commit. **Any hang or wrong checksum: debug it before Task 4.**

### Task 4: CORE and PER OFF, approach A

**Files:** modify `dpll3-idle.c`, `pm34xx.c`, `cpuidle34xx.c`, `pm.h`, `pm-debug.c`, `idle-policy-3xxx.h`; create `scripts/off-host/dpll3_idle_test.c`, `scripts/test_dpll3_idle.py`

**Produces:**
- `bool omap3_dpll3_idle_possible(void)`: all of v47's checks, changes nothing, ignores the `enable` parameter
- `bool omap3_dpll3_idle_enter(bool off)`: with `off`, also saves the scratchpad and does not need `enable`
- `void omap3_dpll3_idle_exit(void)`: unchanged
- `u32 omap3_core_off_budget`, debugfs `pm_debug/core_off_budget`, 0 at boot; one less per CORE OFF entry
- `bool omap3_core_off_allowed(void)`: budget left, `omap3_core_off_possible`, `omap3_dpll3_idle_possible()`, and CAM, DSS, IVA2, SGX and USBHOST already OFF

- [ ] **Step 1:** Write the failing test. It compiles `dpll3-idle.c` against stub headers that log each register write and call. Assert:
  - `enter(true)` logs exactly: M2 to 2 with the half refresh rate, scratchpad save, `AUTO_CORE_DPLL` = 1
  - the scratchpad save sees M2 = 2 and `AUTO_CORE_DPLL` = 0
  - `exit()` logs: `AUTO_CORE_DPLL` = 0, then M2 to 1 with the full rate
  - with any one check failing, `possible()` is false and `enter(true)` logs nothing
  - `enter(false)` never saves the scratchpad and obeys `enable`, as in v47
- [ ] **Step 2:** `python3 -I scripts/test_dpll3_idle.py` fails: no such function.
- [ ] **Step 3:** Implement. Test passes.
- [ ] **Step 4:** `omap_sram_idle()`, in this order. Entry: secure RAM save (failure means retention, and PER to retention too), PER's wake-up dependency on WKUP set (erratum 1.45, from the reference), I/O chain armed, `omap3_dpll3_idle_enter(core_next_state == PWRDM_POWER_OFF)` as the last step before the WFI. If it returns false for OFF, that idle is retention.
- [ ] **Step 5:** Exit when CORE was OFF: control module and INTC, CM, **SRAM**, SMS, `SDRC_POWER`, and only then `omap3_dpll3_idle_exit()`. Exit when CORE was not OFF: `omap3_dpll3_idle_exit()` first, as in v47. Then the dependency and the I/O chain off again. Nothing before the SRAM restore may call a function in SRAM.
- [ ] **Step 6:** `omap3_enter_idle_bm()` passes `omap3_core_off_allowed()` as `core_off_ok`. `omap3_pm_off_mode_enable(1)` now sets OFF for CORE, PER and the domains CORE OFF depends on.
- [ ] **Step 7:** Check with `objdump` that `omap_sram_idle()` has no call through an SRAM pointer between the return of `cpu_suspend()` and the SRAM restore on the OFF path.
- [ ] **Step 8:** All PC tests, `checkpatch`, build, keep as v54, export, commit.

### Task 5: Test mode for CORE OFF

**Files:** modify `scripts/power-log.sh`

- [ ] **Step 1:** Add mode `off [SECONDS] [BUDGET]`: phases `stop1 off1 stop2 off2`, both with the DPLL3 stop on, so that only OFF differs. `BUDGET` (default 1) is written before each `off` phase. Log per phase: OFF, RET and refused counts of MPU, CORE and PER, the state of the five device domains, `secure_ram_save*`, M2, `AUTO_CORE_DPLL`, both refresh registers, `SDRC_POWER`, and new kernel messages. Checksum after every phase.
- [ ] **Step 2:** The `EXIT` trap sets budget 0, `enable_off_mode` 0 and the DPLL3 switch off. ShellCheck is clean. Commit.

### Task 6: v54 on the phone (owner present)

Each step only if the one before passed. The watchdogs run, `wait-nolo.sh` runs on the PC. Tell the owner first: if the phone hangs with the cable out, it resets into Harmattan after about 30 s; plugging the cable in at once gives the PC a chance to catch it.

- [ ] **Step 1, cable in, `enable_off_mode` 0:** no new warnings; `power-log.sh dpll3` within 1 mA of v52.
- [ ] **Step 2:** Find out whether CORE can go OFF with the cable in and the USB gadget unbound for 60 s. If yes, do step 3 that way first, since the PC then catches a reset.
- [ ] **Step 3:** `power-log.sh off 20 1`: one CORE OFF entry per phase. Pass: CORE's OFF count is 2, checksums right, M2, refresh and `SDRC_POWER` as before, SSH back after the replug.
- [ ] **Step 4:** Budget 10, then 100. Pass: as step 3, no failed secure save left unhandled, no new kernel errors except from the drivers of stage 5 (I2C, SSI, mailbox, UART), which are listed.
- [ ] **Step 5:** `power-log.sh off 30` without a limit, about 3 minutes. Write down the current against the DPLL3 stop.
- [ ] **Step 6:** Wake-up from OFF by RTC alarm, volume key, power key and USB plug, one each.
- [ ] **Step 7:** With the owner's OK for the time: enough runs for 1,000 CORE OFF entries with checksums.
- [ ] **Step 8:** Reboot once after OFF entries: back in NOLO, no interrupt storm (`pm_io` count under 10).
- [ ] **Step 9:** `docs/hardware/power.md`, `docs/HANDOFF.md`, commit. Write the plan for stages 5 to 7.

## Not in this plan

- Drivers that lose their state (stage 5), Nokia's TWL scripts (stage 6), latencies (stage 7).
- Advisory 1.40 (the ROM does not set up the SDRAM's CKE pad): it concerns booting from external RAM. The pads are saved and restored with the others; Task 6 step 3 compares them.
- The boot hang seen once on v51. If it returns, the early watchdog should save its log.
