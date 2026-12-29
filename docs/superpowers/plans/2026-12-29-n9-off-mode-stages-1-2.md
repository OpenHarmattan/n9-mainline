# N9 OFF mode, stages 1 and 2: implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [x]`) syntax for tracking.

**Goal:** A kernel that reboots safely (v51), then one with everything OFF mode needs but with OFF still refused (v52).

**Architecture:** Small patches on branch `n9-off` in `external/linux`, from `n9-v50`. Stage 1 changes only the reset. Stage 2 adds the save and restore code, reached only when a power domain is asked to go OFF, which a `LOCAL` patch refuses. Stages 3-7 get their own plan once v52 has run on the phone.

**Tech stack:** Linux 7.4 (C, ARM assembly, device tree), POSIX `sh`, host tests in C and Python.

**Spec:** `docs/superpowers/specs/2026-12-29-n9-off-mode-design.md`

**Reference:** `external/linux_mainline_rm696` (6.18, read only), notes in `external/rm696_mainline_port/NOTES.md` ("CORE OFF"). Credit it and Nokia's 2.6.32 in each patch that follows them.

## Global constraints

- RAM boot only. Never write OneNAND or eMMC. Phone tests need the owner present; longer than about 5 minutes needs their OK each time.
- `ti,twl4030-power` stays as it is: no TWL sleep scripts in v51 or v52.
- N9-only behaviour is keyed on `of_machine_is_compatible("nokia,omap3-n9")`; chip errata on `cpu_is_omap3630()`.
- No `Signed-off-by`. `checkpatch` clean, no new `dtbs_check` warnings. The `LOCAL` patches stay last.
- No behaviour change in idle against v50, measured in Task 8.

## Review focus

- Reboot from Debian, not only the rescue system: it must also come back (Task 2).
- Reboot after a kernel panic (`panic=10`) uses the same reset: it must come back, and ramoops must survive (Task 2).
- Someone writes 1 to `enable_off_mode` on v52: refused with an error, and idle goes on as before (Task 3).
- The secure RAM area is missing from the DT, or above 0x90000000: boot goes on, with a warning, and OFF is marked impossible (Task 4).
- An I/O wake-up arrives while the chain is being armed: no interrupt storm, keys and Wi-Fi still wake the phone (Tasks 7 and 8).

---

### Task 1: Global software reset on the N9

**Files:** modify `external/linux/arch/arm/mach-omap2/prm3xxx.c`

**Produces:** `static u32 omap3xxx_prm_reset_bit`, default `OMAP_RST_DPLL3_MASK`.

- [x] **Step 1:** `git -C external/linux switch -c n9-off n9-v50`
- [x] **Step 2:** `omap3xxx_prm_dpll3_reset()` writes `omap3xxx_prm_reset_bit`; `omap3xxx_prm_init()` sets it to `OMAP_RST_GS_MASK` on `nokia,omap3-n9`. Rename the function to `omap3xxx_prm_reset_system()` and update its comment and the one user in `omap3xxx_prm_ll_data`. The comment says why: DPLL3's warm reset drives SYS_OFFMODE low, which runs the TWL's sleep script.
- [x] **Step 3:** Put the patch below the two `LOCAL` ones: commit, then `git rebase --onto` so that it sits on `8ec789d8950`, with the `LOCAL` commits on top. Check: `git log --oneline -3` shows the two `LOCAL` commits first.
- [x] **Step 4:** `scripts/checkpatch.pl --strict -g HEAD~2` prints 0 errors, 0 warnings, except the missing `Signed-off-by`.
- [x] **Step 5:** `scripts/dev.sh scripts/build-kernel.sh`, then keep it: `cp build/zImage-n9 build/zImage-n9-v51`, `cp build/zImage-n9-rescue build/zImage-n9-v51-rescue`, `cp -a build/modules build/modules-v51`.

### Task 2: Reboot test on the phone

**Files:** create `scripts/reboot-test.sh`

**Interfaces:** `scripts/reboot-test.sh IMAGE COUNT`; log in `build/hw/reboot-<date>-<time>/log.txt`.

- [x] **Step 1:** Write the script. Each round: start `NOLO_WAIT=180 scripts/wait-nolo.sh IMAGE`, wait up to 90 s for SSH to the rescue system, log `/proc/sys/kernel/random/boot_id`, `uname -r` and the reset source (`/sys/class/watchdog/watchdog0/bootstatus`), then run `reboot`. A round is `NOLO` when the waiter loads the image again and the boot ID differs, `HARMATTAN` when USB shows Nokia's 0421 with another product ID, `DEAD` when neither happens in 180 s. Stop at the first `DEAD` or `HARMATTAN`, since only the owner can go on from there. Refuse to start if `pgrep -f wait-nolo` finds one.
- [x] **Step 2:** `shellcheck scripts/reboot-test.sh` prints nothing.
- [x] **Changed after the review:** the script resets once with sysrq-b before the orderly reboots, because the watchdogs can still save the phone then. The reset runs from SRAM with the SDRAM in self-refresh (advisory 1.51).
- [x] **Step 3 (owner present):** `scripts/reboot-test.sh build/zImage-n9-v51-rescue 10`. Pass: 10 rounds, none `DEAD`. Write down how many were `NOLO`: this answers the open item about the USB mode.
- [x] **Step 4 (owner present):** Boot v51 Debian and run `systemctl reboot` once. Pass: NOLO or Harmattan without help.
- [x] **Step 5 (owner present):** In the rescue system, `echo c >/proc/sysrq-trigger` with a waiter running. Pass: it comes back within 60 s, and the next boot has the panic in `/sys/fs/pstore`.
- [x] **Step 6:** Results into `docs/hardware/boot.md`. Commit the script and docs. **If any round was `DEAD`, stop: stage 6 may never run on this reset.**

### Task 3: Refuse OFF for now

**Files:** modify `arch/arm/mach-omap2/pm-debug.c`

- [x] **Step 1:** `option_set()` returns `-EOPNOTSUPP` for a nonzero write to `enable_off_mode`, before it stores the value. Commit as `LOCAL: ARM: OMAP3: PM: Refuse OFF mode until it is ready`, last in the series.
- [x] **Step 2:** The test runs in Task 8: `echo 1 >/sys/kernel/debug/pm_debug/enable_off_mode` fails, and `cat` still prints 0.

### Task 4: Secure RAM saved before every CORE OFF

**Files:** modify `pm34xx.c`, `control.c`, `omap-secure.c`, `omap-secure.h`, `pm.h`, `pm-debug.c` in `arch/arm/mach-omap2/`, and `omap3-n9.dts`

**Produces:** `phys_addr_t omap3_secure_ram_storage`; `u32 omap3_save_secure_ram(phys_addr_t pa, int size)`; `static int omap3_save_secure_ram_context(void)` (negative: failed); `bool omap3_core_off_possible` (false without a usable area).

- [x] **Step 1:** DT: `/reserved-memory/secure-ram@8f100000`, `reg = <0x8f100000 0x10000>`, without `no-map`.
- [x] **Step 2:** `OMAP3_SAVE_SECURE_RAM_SZ` becomes 0xC040 on the N9 only; other HS boards keep 0x803F and their `kmalloc` buffer. Pass the size as a variable, not a second macro at each caller.
- [x] **Step 3:** Buffer lookup: use the DT area only if it is large enough and ends at or below 0x90000000. Otherwise `kmalloc` as today, `pr_warn`, and `omap3_core_off_possible = false` on the N9.
- [x] **Step 4:** Replace the endless loop on an error with the return value. In `omap_sram_idle()`, after `omap3_intc_prepare_idle()` and only when CORE is to go OFF: a negative result changes CORE's next state to retention for this idle, redoes `omap3_vc_set_pmic_signaling()`, and puts the OFF request back after wake-up.
- [x] **Step 5:** Counters in `pm_debug/`: `secure_ram_saves`, `secure_ram_save_fails`, `secure_ram_save_ret`.
- [x] **Step 6:** Checkpatch, build, commit (code and DT as separate patches).

### Task 5: Registers the ROM gets wrong

**Files:** modify `pm34xx.c`, `control.c`; `kernel/n9.config`; `scripts/check-config.sh`

- [x] **Step 1:** SDRC_POWER: drop `cpu_is_omap3430()` from both tests around the WFI in `omap_sram_idle()`, so they match the scratchpad's test in `control.c`.
- [x] **Step 2:** `omap3_save_scratchpad_contents()` runs with interrupts off (`local_irq_save`), and a clock notifier on `dpll1_ck` calls it at `POST_RATE_CHANGE`.
- [x] **Step 3:** Erratum 1.107, `cpu_is_omap3630()` only, at boot from `prcm_setup_regs()`: set `OMAP3430_EN_MPU_MASK` in `OMAP3430_CM_SLEEPDEP` of USBHOST, SGX, CAM, DSS and PER, wait 100 us, put the old values back.
- [x] **Step 4:** `CONFIG_OMAP3_L2_AUX_SECURE_SAVE_RESTORE=y` (service ID 43, the default) in `kernel/n9.config`, and in `check-config.sh`'s list.
- [x] **Step 5:** Checkpatch, build, one commit per step.

### Task 6: GPIO outputs held over PER OFF (erratum 1.45)

**Files:** create `arch/arm/mach-omap2/gpio-pads-3xxx.h`, `scripts/off-host/gpio_pads_test.c`, `scripts/test_gpio_pads.py`; modify `pm34xx.c`

**Produces:** `static inline int omap3_gpio_pads(int gpio, u16 pads[2])`: number of pads that can carry the GPIO (0-2) and their CONTROL offsets; `omap3_gpio_pads_hold()`, `omap3_gpio_pads_restore()`.

- [x] **Step 1:** Failing host test, built with `gcc` like `scripts/dpll3-host`. GPIO → pads: 34 → 0x7a; 43 → 0x8c; 44 → 0x9e; 60 → 0xc6; 63 → 0xce; 92 → 0x108; 32 → 0x238; 126 → 0x132 and 0xa56; 120 → 0x144 and 0x1a2; 182 → 0x1de; 187 → 0x23a; 0, 31, 33 and 192 → none. Every GPIO from 32 to 191 has at most two pads, and no offset belongs to two GPIOs.
- [x] **Step 2:** `python3 -I scripts/test_gpio_pads.py` fails: the header is missing.
- [x] **Step 3:** Header: Nokia's table, `gpio_pad_ranges` in the reference's `pm34xx.c`. If the test finds two GPIOs on one pad, check TI's manual and note it in the patch; do not weaken the test silently.
- [x] **Step 4:** Hold: for each pad in mode 4 whose GPIO is an output, set the pad to input with a pull at the driven level (0x11c high, 0x10c low), switch the GPIO to input, then the pad to mode 7. Restore: the outputs first, then the pads. Hold runs before `cpu_cluster_pm_enter()`, restore after `cpu_cluster_pm_exit()` and also when the enter call fails. Both only when PER is to go OFF.
- [x] **Step 5:** Test passes. Checkpatch, build, commit in both repositories.

### Task 7: Wake-up from the pads

**Files:** modify `prm3xxx.c`, `prm3xxx.h`, `pm34xx.c`, `omap3-n9.dts`, `omap3-n950-n9.dtsi`

**Produces:** `void omap3_prm_io_wakeup_arm(void)`, `void omap3_prm_io_wakeup_disarm(void)`

- [x] **Step 1:** Arm sets `EN_IO` and `EN_IO_CHAIN` in `PM_WKEN` of WKUP and waits up to 100 us for `ST_IO_CHAIN`. Disarm clears both and acknowledges `ST_IO_CHAIN`. Called right around the WFI when CORE's next state is below ON. `EN_IO` is off at other times, on 3630 only.
- [x] **Step 2:** `PIN_OFF_WAKEUPENABLE` on the pads of the GPIO interrupts we use: 0x208a (Wi-Fi), 0x2182 (modem, all three states), 0x207a (modem reset), 0x20c8 (touch), 0x20f6 (light), 0x211a (Bluetooth), 0x20b2 (headphone codec). `sys_nirq` has it already. Add a pinctrl entry where the pad has none, and keep NOLO's pull. Not the broken accelerometer's two pads.
- [x] **Step 3:** `dtbs_check` as in `docs/hardware/boot.md`: no new warnings. Commit code and DT separately.

### Task 8: v52 on the phone, and wrap up

- [x] **Step 1:** Rebase so the three `LOCAL` patches are last. Build and keep as v52, as in Task 1 step 5. All `scripts/test_*.py` and `scripts/test_led.sh` pass.
- [x] **Step 2 (owner present), rescue, cable in:** no new warnings in `dmesg` against v51; `secure_ram_saves` 1 and `secure_ram_save_fails` 0; the OFF request is refused (Task 3 step 2).
- [x] **Step 3 (owner present), rescue, cable out:** `scripts/power-log.sh dpll3`, about 2 minutes. Pass: each phase within 1 mA of v47's (18.5 locked, 16.0 stopping, SIM in and modem off), CORE retention at least 90 %, no wrong checksum.
- [x] **Step 4 (owner present), Debian:** touch, keys, Wi-Fi and Bluetooth connect, a short quiet sound, modem registers. `/proc/interrupts` for the PRCM line grows by less than 100 a second when idle.
- [x] **Step 5:** Export the patches as in the handoff. `docs/hardware/power.md`, `docs/HANDOFF.md` and the "never write `enable_off_mode`" notes updated. Commit.
- [x] **Step 6:** Write the plan for stages 3 and 4.
