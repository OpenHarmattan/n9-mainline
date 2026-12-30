# n9-mainline: handoff

The current state, for whoever continues the work. Keep it short: findings go in [hardware/](hardware/README.md),
decisions in [decisions.md](decisions.md). Everything older is in [history.md](history.md).

**Last updated: 2026-12-30.** Baseline: Linux v7.4 + 124 patches, kernel version **v66** (branch `n9-v66` in
`external/linux`, published and the default on GitHub; image `build/zImage-n9-v66`, rescue image `build/zImage-n9-v66-rescue`). Merged into `main` on
2026-12-30 with OFF mode off by default. Debian ran it that day with OFF disabled, without new errors. Do not use v56: its idle table keeps CORE awake.

## Start here: OFF mode

- **Done:** stages 1 and 2 of the [design](superpowers/specs/2026-12-29-n9-off-mode-design.md), by
  [this plan](superpowers/plans/2026-12-29-n9-off-mode-stages-1-2.md). v51 reboots with the global software reset, and
  v52 adds the groundwork but still refuses OFF. Both ran on the phone: [boot.md](hardware/boot.md),
  [power.md](hardware/power.md).
- **Done:** stages 3 and 4, by [this plan](superpowers/plans/2026-12-29-n9-off-mode-stages-3-4.md). v53 lets MPU and NEON
  go OFF in idle, v54 also CORE and PER. **CORE OFF works in rescue:** 2,919 entries in one boot without an error, wake-up
  by RTC, keys and USB (perhaps by the timer, see power.md), normal reboot afterwards. OFF needs both `pm_debug/enable_off_mode` and a number in `pm_debug/core_off_budget`, which are 0 at boot. Debian has
  run v59 and v66 with OFF disabled, never with it enabled.
- **In progress:** [the plan for stages 5 to 7](superpowers/plans/2026-12-29-n9-off-mode-stages-5-7.md), approved by the
  owner on 2026-12-29. All of it so far in rescue, details in [power.md](hardware/power.md):
  - v55: MPU OFF no longer costs power. v57: shorter wake-up (v56, with Nokia's idle table, kept CORE awake: do not use).
  - v58: Nokia's TWL scripts. `reboot`, watchdog reset and power-off all came back without a battery pull.
  - **Until 2026-12-30 CORE OFF saved nothing** (cause below). With the OFF signal (`AUTO_OFF`, `sys_off_mode`) nearly every CORE OFF turns back
    before the oscillator stops, also with the scripts. Without the signal it lasts until the timer and saves 0.5 to 1 mA.
    Stock uses the same signal and rests in OFF, so the cause was on our side ([power.md](hardware/power.md), 2026-12-30).
    **The SoC turns back only when every domain is OFF and `AUTO_OFF` is set, so in the last step to device OFF** (v63d); with DSS and USBHOST
    in retention, or with `AUTO_SLEEP`, it sleeps until the timer. Tables of everything tried: [power.md](hardware/power.md), first section.
  - **Ruled out on 2026-12-30, do not repeat** (v59d to v64d): wake-up sources and pads, the TWL with its signal, EMU, IVA2, SGX, CAM, the SHA unit,
    stock's PRCM settings in groups, the oscillator's stop, VP voltage, IVA2's resets, DPLL2, DPLL4's outputs, SmartReflex idle, the bias cell of the MMC1/SIM pads.
  - **Cause found on 2026-12-30: the `sys_nirq` pad had no wake-up bit in our device tree.** Clear: 306 of 322 CORE OFF ended early; set: 0 of 48
    (v64d rescue, `sys_off_mode` parked). Table at the top of [power.md](hardware/power.md). Patch `c516490c1f2` on kernel branch `n9-v65d`,
    image `build/zImage-n9-v65d-rescue`: works in rescue without help (0 of 52 early).
  - **`sys_off_mode` connected (v65d rescue, 2026-12-30): over 460 CORE OFF in one boot, none early, no error or reset. No saving with the cursor blinking.** 25 s phases:
    16.1 and 12.5 mA without a limit against 11.9 and 12.3 with only the DPLL3 stop. The samples go down to 5 mA and up to 38. Best explanation, not
    proven: about 5 CORE OFF a second, each too short (0.22 s at most) to pay for its way in and out.
  - **In long sleeps OFF draws 5 mA** (4 of 4, about 5 s each; the DPLL3 stop alone 12). **The blinking console cursor wakes the phone every 0.21 s**, also
    with the screen dark. It can be switched off (`fbcon/cursor_blink`).
  - **Where the saving is (v66, 2026-12-30):** OFF mode without any CORE OFF gives a steady 9 mA against 12 to 13, as the MPU and unused domains go OFF. CORE OFF in
    idle adds nothing to that yet: one costs about 1.5 to 2.2 mAs and pays only from about 0.4 to 0.6 s on (estimate). In sleeps of 5 s it draws 5 mA.
  - **v66** (ran in rescue with OFF, in Debian without it, no new errors) = v59 + five patches: the EMU fix, `&sham` off, the `sys_nirq` wake-up bit, no pull-ups on
    `sdrc_cke0/1`, and on the N9 CORE OFF only for sleeps of 300 ms or longer, **which in practice means never**. No diagnostic switches. OFF is still disabled at boot. Image
    `build/zImage-n9-v66-rescue`, modules `build/modules-v66`.
  - **Next: CORE OFF in suspend,** branch `n9-suspend-off`: [design](superpowers/specs/2026-12-30-n9-suspend-off-design.md) approved, [plan](superpowers/plans/2026-12-30-n9-suspend-off.md)
    approved, tasks 1 to 3 (PC) done and reviewed. **v67 is built (127 patches, kernel branch `n9-v67`, `build/zImage-n9-v67[-rescue]`, `build/modules-v67`),
    boots cleanly in rescue.** Its dry run reset the phone: three users of I2C in the last suspend
    phase ([power.md](hardware/power.md)). **v72 (133 patches, kernel branch `n9-v72`, `build/zImage-n9-v72[-rescue]`, `build/modules-v72`) fixes them and a rare boot without USB. The dry run passes 3 of 3, and
    suspend to retention works: 3 of 3 sleeps, woken by the RTC, 11 to 12 mA.** The watchdogs work in suspend; **without a cable
    the phone stays off after such a reset** until the alarm starts it (power key and cable not tested in that state). v74 (134 patches, `n9-v74`, same file names) keeps the TWL's watchdog running in tests too. **Suspend to CORE OFF works on v74 in rescue:
    37 of 37 sleeps of 8 to 20 s (4 of them on v73), 19 of them with `sys_off_mode` connected; woken by RTC, power key and USB; both watchdog tests and a `reboot` afterwards passed. It draws 7 mA
    (retention 12), so the goal of 5 is missed.** Tasks 4 and 5 are done. **Up to v74 suspend cannot last longer than about 30 s: the TWL5031's watchdog cannot be stopped and
    resets the phone** (found in Task 6, [power.md](hardware/power.md)). Next: feed it during suspend (below), then Task 6 again, one boot in Debian, and the merge. The changes since v67 are reviewed. Do not use v68 (no RNG, slow SSH). Both watchdogs stop in suspend; v67 can keep the SoC's one running.
  - **Feeding the watchdog in suspend: v78** (142 patches, kernel branch `n9-v78`, `build/zImage-n9-v78[-rescue]`, `build/modules-v78`), by the approved
    [design](superpowers/specs/2026-12-30-n9-suspend-watchdog-design.md). Cable in: 60 s asleep, about 12 ms awake per feeding (both v75), and 15 of 15 alarms close to a feeding (v78), 2 of them exactly on it. v75 had an independent review; what came after it has not: the fix for lost wake-ups, `suspend_max_sleeps`, the PRCM fix
    and the `bq2415x` deadlock fix.
  - **To finish the suspend work, in this order:**
    1. PC, no owner: an independent review of what is new since v75 (`git -C external/linux range-diff f55d1639085..n9-v75 f55d1639085..n9-v78`), above all the fix for lost wake-ups. Also
       the PRCM fix (33f7ab0e5a7) and the probe warning in `twl4030_wdt`: they came after the review but are in `n9-v75` already.
    2. Cable in, no owner: `bash build/feed77.sh 590 feed 15 --cable` again, for more alarms exactly on a feeding (2 so far, the design wants 10; count `came during suspend, resume` in the log). The feeding lies at a
       start of about 890 to 905 ms, but the script then searches 0 to 36 ms after its edge, mostly too late: narrow that first.
    3. Cable out, owner present, about 15 minutes, `scripts/suspend-test.sh` with: `off 3`, `long 60`, `long 120`, `long 300`, `key 120` (skip it if the worn power key fails), `usb 120`. Before each: note the boot id, start the
       test, wait for READY, then ask the owner to pull the cable. After the LEDs flash three times they plug it back in, and `build/collect.sh BOOTID` fetches the result. The first real CORE OFF with feedings is `long 60`.
       Read the current from the `GAUGE` line: 7 mA is expected, plus less than 0.5 for the feeding.
    4. Debian with v78, OFF disabled, owner present: install the modules (phone off), then Wi-Fi, Bluetooth, charging, sound, `reboot`.
    5. If all pass: v78 as the new baseline and the merge into `main`, both the owner's decision.
    **Keep the battery within reach until step 3 has passed.**
  - **Owner's decision needed:** after a sleep of 60 s with the cable in the charger reports an overvoltage and charging stays off until the next boot, probably a false alarm ([power.md](hardware/power.md)). Helpers in the ignored `build/`:
    `resc.sh` (a command on the phone), `collect.sh BOOTID` (waits for a cable-out test's result), `wdt-dry.sh`, `wdt-stop.sh`, `wdt-one.sh`, `wdt-reg.sh` (watchdog checks, cable in), `feed77.sh SECONDS MODE` (runs `suspend-test.sh`, saves the log after each sleep). Run `scripts/wait-nolo.sh` with the
    rescue image next to every test. With the cable out, one gauge reading at wake-up says little: use the `GAUGE` line ([power.md](hardware/power.md)).
  - **Left from the review of v67 to v74, none urgent:** `omap3_pm_suspend()` returns 0 if its setup fails; `twl4030-usb` registers its PHY before it has its regulators; the `bq2415x` message is imprecise about when
    the work runs; the RNG claim is measured on the N9 only; one overlong line in the message of the PHY polling patch.
  - **Also open (the owner decides):** `enable_off_mode` without CORE OFF under Debian, for the 3 mA; the wake-ups from CORE OFF in idle by keys and USB on v66, and
    `reboot` after it; the cursor off while the screen is dark.
  - **Tests on v66:** `build/off-v66.sh` (phone), `off-v66-host.sh` (PC: boot and arm), `off-v66-collect.sh` (PC: wait for the cable, fetch), `off-phase-sum.py`.
    After the image was built only a comment and the message of the C7 patch changed; `n9-v66-asrun` is the branch as it was built.
  - **Tests with the diagnostic switches:** v64d rescue, on it `build/off-ana.sh` (phone), `off-ana-host.sh` (PC: boot and arm) and `off-ana-collect.sh` (PC: wait for the cable,
    fetch, evaluate with `off-wake-sum.py`); `build/resc.sh` runs a command on the phone. They park the pad of `sys_off_mode` (0x48002a18, low half
    0x011f), so no supply is cut, and remove the pull-ups of `sdrc_cke0/1`, which v66 does itself. `/sys/module/pm34xx/parameters/off_last` takes `address,mask,value` for the WFI only.
    Tell the owner the risk before each cable pull.
  - **Never run the reference kernel with OFF mode again:** it reset the phone twice in rescue, and once it stayed dark for some minutes.
  - Left of Tasks 4 to 6: the four wake-ups from OFF on v58, `reboot` after OFF, and the acceptance runs.
  - **Once v58 has run, do not `reboot` from v50 or older** (cold DPLL3 reset): the phone could stay dead. Power off first.
- **v66 on Debian (2026-12-30, OFF disabled):** checks, load test, `reboot`, touch and quiet tones passed, see [power.md](hardware/power.md). Not tested
  there: a Wi-Fi or Bluetooth connection, vibration, calls, running without the cable, OFF mode.
- **Diagnostic kernels, not for `main`:** `n9-v55d` to `n9-v59d` are the version plus switches in
  `/sys/module/pm34xx/parameters/off_skip` (1: PER does not wake with WKUP, 2: no pad wake-ups, 4: no OFF signal), images
  `build/zImage-n9-v5Xd-rescue`. v58d and v59d also print the TWL's contents (`TWLDUMP`). The tests for them are in the ignored `build/`:
  `off-wake.sh`, `off-ladder.sh`, `off-cause.sh`, `off-emu.sh` (v60d), `v58-cycle.sh`.
- **Kernel branches** in `external/linux`: `n9-v66` is the working branch; `n9-off` is still v59. Images
  `build/zImage-n9-v59[-rescue]`, modules `build/modules-v59`; the same for v52 to v58.
  `zImage-n9-v52-storm-rescue` is v52 before its interrupt fix: do not use it. Debian has v66's modules installed.
- **One boot of v51 in 36 hung** before the initramfs, cause unknown. From v52 on the watchdog runs during boot, so a
  hang should end in a reset with its log in pstore: look there first. `sh build/hang-hunt.sh 20` repeats the test
  with a diagnostic v51 (about 15 minutes, owner's OK).
- **Do not** switch the cpuidle governor: it can crash the phone.
- **Only on the owner's PC:** the kernel branches between v50 and v66, the diagnostic ones, and the scripts and logs in `build/`.
- **Never sleep with v75, v76 or v77d:** an alarm, key or cable during a feeding is lost and the phone sleeps on. v76 did that on 2026-12-30, and the battery had to be taken out. Fixed in v78.
- State on 2026-12-30, 23:30: phone opened (battery within reach), on the cable, running v78 rescue with OFF disabled, battery 90 %. A `wait-nolo.sh` with the v78 rescue image, started by Claude, runs until about 03:17 on 2026-12-31 and may be stopped. A reboot can skip NOLO's
  USB mode and end in Harmattan's charging screen: pull the cable, wait until the phone is off, plug it in again. Debian still has v66's modules. v65d is v64d + the `sys_nirq` patch.

## Goal

1. A mainline Linux kernel for the Nokia N9 (RM-696), with every patch written to go upstream.
2. A fully working plain Debian 13 "trixie" armhf on it.
3. Long term: Harmattan's interface on Qt 6.

What works is listed in the [README](../README.md#what-works), with test details in
[hardware/README.md](hardware/README.md).

## Next steps

1. **Kernel (the focus here):** OFF mode, see above. Then cameras, NFC, GPS, FM radio, TV out and Bluetooth call audio.
2. **Harmattan on Qt 6:** a friend of the owner is doing the recompilation, so it is not a task here. The GPU moves
   up if that work needs it. Background in [desktop.md](desktop.md).

### Open items

- **Desktop:** `scripts/build-rootfs.sh desktop` has not been run since its last changes. Run it once while the
  phone is off.
- **Modem:** outgoing calls and PIN entry are untested, as is a call with USB unplugged. The other side may
  hear an echo. **The SIM is prepaid: send and dial nothing without asking the owner.**
- **Idle power:** DPLL3 stop (v47) saves about 2.5 mA and is off by default. A one-hour unplugged
  `scripts/power-log.sh soak 3600` was proposed before turning it on.
- **Bluetooth:** the OBEX-push crash was seen on v25 and not on v26, cause unknown. Review minors to fix before
  sending patches are in [bluetooth.md](hardware/bluetooth.md).
- **Battery:** a charge to full and the capacity estimate under charge, see [battery.md](hardware/battery.md).
- **Display:** tearing-effect sync, low-power mode and rotation for a UI, see [display.md](hardware/display.md).
- **Audio:** the speaker amplifier may stay on after a crash into the rescue system until
  `scripts/audio-rescue-load.sh` runs, see [audio.md](hardware/audio.md).
- **The one-hour Debian uptime test:** only when the owner asks.
- **v52 on Debian:** Wi-Fi association, a Bluetooth connection and vibration are untested; scans work.
- **Reboot skipping NOLO's USB mode:** seen at times up to v50. With v51's reset all 32 requested resets came up in it.
- **Upstream:** nothing is sent until everything on the N9 works (owner, 2026-12-19). The owner then adds
  `Signed-off-by`. The Bluetooth and serial series wait in `kernel/upstream/`, and the steps before sending are
  in [bluetooth.md](hardware/bluetooth.md). Patches 0001 and 0002 also need a check on the
  N950, and whether it wants the ROM RNG of patch 0004 too (if it is an HS chip).

### Questions for the owner

- Keep Harmattan (dual boot), or Debian only?
- Stay with RAM boot and the stock kernel flashed, or start planning a flashed kernel?

## Working with the phone

The full workflow, with recovery and SSH options, is in
[hardware/boot.md](hardware/boot.md#hardware-workflow-that-works).

```sh
scripts/dev.sh scripts/build-kernel.sh        # kernel, modules and initramfs
cp build/zImage-n9 build/zImage-n9-vN          # keep each version, also -rescue and build/modules
scripts/build-rootfs.sh modules               # new modules into Debian; phone off
pgrep -af wait-nolo                           # must print nothing
scripts/wait-nolo.sh build/zImage-n9-vN       # then plug in the powered-off phone
ssh -o UserKnownHostsFile=build/reference/known_hosts_debian -o HostKeyAlias=n9-debian root@192.168.2.15
```

- End a session with `systemctl poweroff`, and stop the waiter first.
- Keep `NOLO_WAIT=14400 scripts/wait-nolo.sh ...` running in the background during risky tests. Without it, a
  reset ends in Harmattan.
- Keep the screen dark when it isn't needed: it is an OLED and can burn in.
- For current measurements, note whether the SIM is in. Without one, and with the modem off, the
  phone draws about 16 mA more.
- The accelerometer of this phone is broken. Ignore `st-accel` errors.
- If VirtualBox has a USB filter for Nokia, it grabs the phone and the transfer stops.

**After changing the kernel**, export the patches again and keep the `LOCAL` ones last (five since v78):

```sh
rm kernel/patches/*.patch
git -C external/linux format-patch --no-signature -o ../../kernel/patches $(cat kernel/BASE)
```

**When a new version becomes the baseline**, publish its kernel branch and make it the default one:

```sh
git -C external/linux push openharmattan n9-vN     # https://github.com/OpenHarmattan/linux
gh api -X PATCH repos/OpenHarmattan/linux -f default_branch=n9-vN
```

**Never commit** firmware, backups, calibration, logs from `build/hw/`, Bluetooth addresses, SIM data or
Wi-Fi passwords. The repository is public.

## Safety rules (non-negotiable)

1. **Never write** the OneNAND `bootloader` (NOLO) or `config` (CAL, per-device calibration)
   partitions.
2. **The stock kernel stays flashed and we only RAM-boot** (`0xFFFF ... -l -b`) until charging
   works on our kernel. The battery is not removable, so charge in Harmattan. *Charging works
   since v17 (2026-12-17), but the rule stands until the owner decides otherwise (see "Questions for the owner"); nothing is flashed without that decision.*
3. **Backups before any RAM boot:** all OneNAND partitions (nanddump), eMMC p2/p3 images,
   and usually p1 contents. The owner opted out of p1 (MyDocs) for this phone on 2026-12-16.
   Keep the stock FIASCO
   `DFL61_HARMATTAN_40.2012.21-3.480.04.1_PR_LEGACY_480_ARM_RM-696_PRD_signed.bin` for a
   full restore. (`scripts/backup-phone.sh` was rewritten on 2026-12-29 and not yet run on a phone. It dumps p1 as a raw image too: `devel-su` on
   Harmattan has uid 0 but no capabilities, so the phone cannot mount p1 read-only to tar it.)
4. **Disable the `ti,twl4030-bci` charger node** in our DT from the first build. Upstream enables
   it through `twl4030.dtsi`, but the N9's TWL5031 has a different charger block (BCC). The
   reference port disables it too.
5. Keep eMMC read-only from test kernels until Debian-on-eMMC is deliberately started.
   Enforced by the initramfs rcS (`blockdev --setro`); OneNAND is read-only in our DT (patches
   0002 + LOCAL 0096).
6. Nokia firmware is harvested from the user's own phone and never redistributed.

## Unverified items to check as we go

- What caused the earlier USB SDK-mode unbinds. The link stayed up after reconnecting the phone.
- Whether p1 is completely empty. The surveyed samples were zero and the owner opted out of a full read. The complete p3 image was verified to be zero.
- flash-kernel's exact db fields for writing an MTD kernel partition with the DTB appended.
- The vibra and its amplifier: part numbers, a rated drive and rest time, real SPI rate and gaps, and the data line's level between transfers (v42, Task 6).
- The FM chip's driver status in mainline.
- `st_accel` failed with -121 on two v41e boots and `ak8975` with -110 on one of them (rescue, staged load); both not investigated.
- How SPI vibration behaves next to audio and Bluetooth (SDMA channels, CPU load): the reference port ran out of SDMA channels with all four McSPI enabled, as they are here.
- Whether NOLO R&D mode has side effects on the N9.
- Why `0xFFFF -b "<cmdline>"` breaks booting on NOLO 2.3.6.
- Whether ramoops survives a manual power cycle (it does survive a warm reboot).
- Whether dual-role MUSB works with a bare `-b` boot (never tested).
- 7.4 logs `onenand_wait: controller error = 0x0400` once at OneNAND probe (3.7 s). Probably a read-ECC
  report from the probe's reads, harmless with everything read-only, but check before ever writing OneNAND.
- The device at i2c-1 0x60 (next to the gauge and charger), no DT node.
- Whether the bq24155 has the LOW_CHG bit (0020 leaves it out to be safe).
- bq2415x on the N900 after 0018 (isp1704 now reports uA): untested, no N900 here.
- `ti-sysc 48318000.target-module: probe ... failed with error -16` (GPTIMER1, likely in use as the
  clocksource; also seen with the refcfg build). `mtdoops` is built in but has no device configured.

## Key references

- Reference port (Harmattan-userspace focused, 6.18):
  - docs: https://zsavajji.github.io/rm696_mainline_port/
  - kernel: https://github.com/zsavajji/linux_mainline_rm696 (branch `rm696`; see
    `arch/arm/boot/dts/ti/omap/omap3-n9.dts` and `arch/arm/configs/rm696.config`)
  - build kit: https://github.com/zsavajji/rm696_mainline_port (branch `master`; UNPORTED.md,
    FIRMWARE.md, NOTES.md)
- Mainline DTs: `arch/arm/boot/dts/ti/omap/omap3-n9.dts`, `omap3-n950-n9.dtsi`, `omap3-n950.dts`
- 0xFFFF: https://github.com/pali/0xFFFF (`src/nolo.c` has the R&D flags)
- openpvrsgx (SGX kernel driver): https://github.com/openpvrsgx-devgroup/linux_openpvrsgx
- 2017–2018 N9 patches (pyrenees DT, touch, apds990x): https://github.com/parazyd/arm-sdk/tree/master/extra/patches/linux-n9-patches
