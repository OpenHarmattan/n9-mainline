# N9 OFF mode, stages 5 to 7: implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** CORE OFF saves at least 3 mA against retention with the DPLL3 stop, and every driver works after it.

**Architecture:** v54 enters OFF safely but draws 7 to 21 mA more. v55 lets DPLL3 stop with the MPU OFF too, removes the I2C wait and fixes the drivers that lose their state. v56 shortens the wake-up and gives idle the N9's own latencies. Only then v57 loads Nokia's TWL scripts, the riskiest part. **This swaps stages 6 and 7 of the design,** so that the cheap causes are gone before that risk is taken. **The full gain can only show with the scripts:** `PRM_VOLTCTRL` has `SEL_OFF` set, so OFF is signalled by a pin, and without scripts VDD1 and VDD2 are probably not lowered. Retention lowers them to 0.975 V.

**Tech stack:** Linux 7.4 (C, device tree), POSIX `sh`, host tests in C run by Python.

**Spec:** `docs/superpowers/specs/2026-12-29-n9-off-mode-design.md`

**Reference:** `external/linux_mainline_rm696` (6.18, read only), `external/rm696_mainline_port/docs/power.md`. Credit it and Nokia's 2.6.32 in each patch that follows them.

## Global constraints

- RAM boot only. Rescue image and eMMC unbound for every OFF test. The owner is present; runs over about 5 minutes need their OK each time.
- `enable_off_mode` and `core_off_budget` are 0 at boot and nothing sets them by itself.
- One wrong checksum or one unexplained reset: stop, and find the cause before any other OFF entry.
- Compare currents only within one boot: the same image differed by 4 mA between two boots.
- **Task 5 needs the owner's explicit OK and a well charged battery** (design). The global software reset of v51 stays in the same kernel.
- Never switch the cpuidle governor. Suspend to OFF stays refused.
- No `Signed-off-by`. `checkpatch` clean. `LOCAL` patches stay last. Images and modules kept per version.

## Review focus

- MPU OFF with CORE in retention at the low L3 rate: the ROM runs on wake-up, and must not touch DPLL3 or the SDRAM (Task 1).
- An I2C transfer that starts right after a wake-up from OFF: it must work without the hwmod's wait (Task 1).
- A driver whose clock stays on over CORE OFF, so its runtime resume never runs: its registers are lost (Task 1, list in step 1).
- The first word from the modem after OFF must not be one that was never sent (Task 1).
- An oscillator that starts too slowly in the cold: only room temperature can be tested, write that down (Task 3).
- `reboot`, power-off and a watchdog reset with Nokia's scripts loaded: the phone must come back without a battery pull (Task 5).

---

### Task 1: v55, DPLL3 stop with the MPU OFF, drivers after OFF (PC)

**Files:** modify `arch/arm/mach-omap2/pm34xx.c`, `dpll3-idle.c`, `scripts/off-host/dpll3_idle_test.c`, `arch/arm/mach-omap2/omap_hwmod_3xxx_data.c`, `drivers/hsi/controllers/omap_ssi_port.c`

- [x] **Step 1:** List every driver of the N9 in CORE and PER (I2C, McSPI, SSI, UART, McBSP, SDMA, HSMMC, GPMC, GPIO, mailbox) with how it restores itself after OFF: runtime resume, `cpu_pm` notifier, `omap3_core_restore_context()`, or nothing. Put the table into `docs/hardware/power.md`. A driver with "nothing" gets a patch here, or a line that says why CORE cannot go OFF while it is in use.
- [x] **Step 2:** Remove `SYSS_HAS_RESET_STATUS` from `i2c_sysc`. After OFF the I2C sets RESETDONE only once I2C_EN is set, so `_enable_sysc()` waits its whole timeout with interrupts off. First check that `omap_i2c_reset()` still waits for RESETDONE itself, and which other users of `i2c_sysc` depend on the flag at boot.
- [x] **Step 3:** SSI port, runtime resume: if `sys_mpu_enable` is set and `SSI_MPU_ENABLE_REG` differs from it, write `0xffffff00` to `SSI_MPU_STATUS_REG` before the enable register is restored.
- [x] **Step 4:** `omap3_dpll3_idle_exit()` waits until `CM_IDLEST_CKGEN` bit 0 shows DPLL3 locked, before the SRAM routine changes M2. After an MPU OFF the CPU comes back through the ROM and skips `wait_dpll3_lock`. Failing test first: with the bit at 0, M2 must not change.
- [x] **Step 5:** Let DPLL3 stop in C6 (MPU OFF, CORE at retention), as its own patch. First read in the TRM and the reference port what the ROM restores from the scratchpad when only the MPU was OFF; if it can touch DPLL3 or the SDRC, save the scratchpad at the low rate as for CORE OFF. The reference stops DPLL3 for every CORE state below ON (`omap3_l3_idle_enter()`).
- [x] **Step 6:** All PC tests and KUnit pass, build without warnings, keep as v55, export, commit.

### Task 2: v55 on the phone (owner present)

- [x] **Step 1:** Boot check as for v54: no new warnings, I2C chips all probe, switches at 0.
- [x] **Step 2:** `power-log.sh off 20 1`, then `off 30 4000000000`. Pass: as v54, and the idle entries per phase are written down. Compare "OFF minus DPLL3 stop" with v54: about +3 mA with one entry per phase (C6), +7.0 and +21.4 mA without a limit. After a change of the CPU rate, read `CM_CLKSEL1_PLL_MPU` before and after an OFF entry.
- [x] **Step 3:** If OFF still draws more, find out what runs in those phases before Task 3: count interrupts and idle entries per state for each phase, and time the first I2C transfer after an OFF entry.
- [x] **Step 4:** Docs, commit.

### Task 3: v56, wake-up time and idle states (PC)

**Files:** modify `arch/arm/mach-omap2/pm.c`, `cpuidle34xx.c`

- [x] **Step 1:** `omap_pm_get_oscillator()`: start-up time 3448 us on `nokia,omap3-n9` and `nokia,omap3-n950` (113 cycles of 32 kHz, Nokia's board files). Expected registers: `PRM_CLKSETUP` 113, `PRM_VOLTSETUP2` 97.
- [x] **Step 2:** On `nokia,omap3-n9`, Nokia's measured latencies, as exit latency / target residency in us: C1 102/101, C2 146/183, C3 252/29177, C4 2309/42648, C5 5611/56119, C6 7685/77616, C7 15818/99114.
  **Taken out again in v57 after the first run of Task 4:** the menu governor then stays in C1 to C3 (`docs/hardware/power.md`).
- [x] **Step 3:** Do not port the reference's `chip_idle_deepest` yet: it overrides the governor. Only if Task 4 shows idles over 100 ms spent in C3 to C6.
- [x] **Step 4:** Tests, build, keep as v56, export, commit.

### Task 4: v56 on the phone (owner present)

- [x] **Step 1:** Boot check. Read back `PRM_CLKSETUP` and `PRM_VOLTSETUP2`.
- [ ] **Step 2:** With the switch at 0, `power-log.sh dpll3`: checksums right, and the share of time in retention not lower than on v54. The new latencies change idle for everyone, not only for OFF.
- [ ] **Step 3:** `power-log.sh off 20 1`, then without a limit. Write down the current and the entries.
- [ ] **Step 4:** Wake-up by RTC, volume keys, power key and USB, one each, as in v54.
- [ ] **Step 5:** Docs, commit. **Report to the owner: the saving so far, and is Task 5 worth its risk? Say plainly that a missed 3 mA goal here does not mean OFF is useless: the voltages are not lowered without Task 5.** Stock's 5 mA was measured with the scripts. If possible, measure VDD1 and VDD2 in OFF first.

### Task 5: v58 (v57 is v56 without the idle table), Nokia's TWL scripts (owner's OK first)

**Files:** modify `drivers/mfd/twl4030-power.c`, `drivers/regulator/twl-regulator.c`, `omap3-n9.dts`, the binding of `twl4030-power`

- [x] **Step 1:** Add the compatible `nokia,twl5031-power-n9` with Nokia's warm reset script, `omap3_idle`'s sleep and wake-up scripts, and the resource table of the reference port. Check every entry against Nokia's published 2.6.32 source, not only against the port. `dtbs_check` shows no new warning.
- [x] **Step 2:** The regulator driver does not write `VREG_REMAP` on the N9, which would undo that table.
- [x] **Step 3:** Leave the power-off path as it is. Show by reading the code that `reboot`, power-off and both watchdogs do not run the sleep script; write the argument into the patch.
- [x] **Step 4:** Tests, build, keep as v57, export, commit.
- [x] **Step 5, phone, battery over 80 %, cable in, switch at 0:** boot, read the scripts and remaps back, then `reboot`, power-off and start, and one watchdog reset. The phone must come back each time. Stop at the first one that does not.
- [ ] **Step 6, phone:** `power-log.sh off` with budget 1, 10, 100, then without a limit, and the four wake-ups.

### Task 6: Acceptance (owner present)

- [ ] **Step 1:** At least 1,000 CORE OFF entries with checksums on the final version, none wrong.
- [ ] **Step 2:** The saving against retention with the DPLL3 stop, same boot. Under 3 mA: ask the owner whether to keep it.
- [ ] **Step 3:** After OFF, in the rescue system with the modules loaded: Wi-Fi scan, Bluetooth scan, a quiet tone, modem link (no call, no SMS, no data), display and touch. List what was not tested.
- [ ] **Step 4:** Debian with the switch at 0: boots, no new errors against v52.
- [ ] **Step 5:** `docs/hardware/power.md`, `docs/HANDOFF.md`, `docs/decisions.md`, commit.

## Not in this plan

- Nokia's retention voltage (0.8375 V) and SmartReflex, L3 scaling, suspend, and turning OFF on by default.
