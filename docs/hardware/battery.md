# Battery and charging

Moved from `docs/HANDOFF.md` on 2026-12-29, wording unchanged.

## Follow-ups

Battery follow-ups, none blocking:
- a charge to full (termination at 100 mA, ~1 h with the display off): **only when the owner
  asks**;
- check the OCV capacity under charge (read 75 % at the start of v17 vs 55 % at the end of
  v16; Harmattan charge in between, or the estimate reads high with current flowing);
- the unknown device at i2c-1 0x60 (answers, no DT node);
- send 0012-0022 upstream (the owner adds `Signed-off-by`; 0018 touches the N900's isp1704,
  untested here).

## Log

**2026-12-17 21:01-21:09 (hardware, v17 into Debian): USB charging works (Task 4 passed).**
- Log `build/hw/charge-test-20261217-2102/`. `bq24153-0` "Charging", mode `auto (host)`;
  battery +355..366 mA for 5 min, 4.019 -> 4.104 V, 28.1 -> 30.5 degC. Registers steady:
  1 = 0x48 (500 mA in, TE, CE, HZ off), 2 = 0x8e (4.20 V), 4 = 0x99 (650/100 mA; bit 7 reads 1),
  5 = 0x04 (LOW_CHG 0), 6 = 0x47 locked (logged). Unplug: path open 5.1 s after the gadget
  disconnect; replug: closed and charging again (+352 mA).
- Open: the OCV capacity read 75 % at the start (55 % at the end of v16): a Harmattan charge in
  between, or the estimate reads high under charge current. Not blocking.
- Not done: a charge to full (termination at 100 mA) - **only when the owner asks**; safety
  rule 2 (RAM-boot only, stock kernel flashed) unchanged.
- ~8 min on v17, `systemctl poweroff` at 21:09:43. Journal errors: all known (BT firmware,
  `/etc/default/locale`, mtdoops without a device, ti-sysc -16 on GPTIMER1, st-accel IRQ
  note on the broken accelerometer).
- Plan ledger: Tasks 1-4 complete; Task 5 = this handoff. Bluetooth gets its own design/plan.

**2026-12-17 ~21:30 (no hardware): v17 built, the bq24153 charger (Task 4 code).**
- Patches 0018 CURRENT_MAX in uA (bq2415x reads uA; isp1704 reports uA, so the N900 keeps its
  limits; N900 untested here), 0019 safety register 6 written first at probe (warns when
  locked: expected on the N9, NOLO left 0x47 = 4.34 V / 950 mA), 0020 LOW_CHG cleared at
  defaults and every tick, 0021 VOREG re-asserted every tick (timer error path if it fails),
  0022 DT `bq24153: charger@6b` (500 mA in, 4.20 V, 650 mA, 100 mA term, 68 mOhm, follows
  `&twl_bcc`; gauge `power-supplies`). LOCAL OneNAND is now 0023. `CHARGER_BQ2415X=y`.
- **Correction to the v16 entry:** mainline bq2415x *does* clear HZ_MODE: `bq2415x_reset_chip()`
  writes control 0x30 at probe. No HZ patch; the hardware check confirms reg 1 bit 1 = 0.
- Build clean, W=1 clean, `dtbs_check W=1` nothing for the new nodes, checkpatch only the usual
  items (strict-only CHECKs follow the file's style). Images `build/zImage-n9-v17`,
  `-v17-rescue`; modules in `/srv/n9-rootfs`.
- Hardware check: **passed** 21:01-21:09 (entry above). To repeat it: `scripts/charge-test.sh`
  (~5 min, reads only), owner unplugs ~15 s, `scripts/charge-test.sh after`.

**2026-12-17 20:46-20:51 (hardware, v16 into Debian): the BCC driver works; the phone does not charge yet.**
- Log `build/hw/bcc-test-20261217-2047/`. About 5 min on v16; `systemctl poweroff` at 20:51:38,
  battery 55 %.
- Passed: probe with the cable in closes the path (3.76 s, `online` 1, CTRL2 0x03); unbinding
  the gauge (`1-0055`) logs "no fuel gauge (-19)" and opens it within 5 s (CTRL2 0x01); rebind
  closes it; unplug opened it 6.2 s after the gadget disconnect (dmesg 239.5 -> 245.8 s), replug
  closed it 3.7 s after reconnect. SSH stayed up. Use dmesg times: the journal stamps are late
  while the NFS root is frozen.
- **Failed: no charging.** bq24153 reg 0 = 0x00 (ready), gauge -160 mA. Its reg 1 = 0x3a has
  **HZ_MODE (bit 1) set**, left by Harmattan/NOLO, so it draws nothing. VBUS does reach it (reg 0
  went 0x02 "no input" -> 0x00 when the path closed). Also reg 2 = 0xa4 = **VOREG 4.32 V**
  (reg 6 = 0x47, 4.34 V ceiling); the BCC guard stops at 4.30 V meanwhile.
- Ruling (ledger): Task 3 complete; the charging check moves to Task 4.
- Task 4 then: re-assert VOREG 4.20 V, the mA/µA CURRENT_MAX fix. (HZ: see the v17 entry,
  the driver's probe reset already clears it.)

**2026-12-17 ~18:05 (no hardware): v16 built, the TWL5031 BCC driver (Task 3).**
- Patches 0014 binding, 0015 `TWL5031_MODULE_BCC` (= the existing `TWL4030_MODULE_PRECHARGE`,
  slave 0x4a base 0xaa), 0016 driver `twl5031_bcc`, 0017 N9 DT node; LOCAL OneNAND is now 0018.
  `n9.config`: `CHARGER_TWL5031_BCC=y`, HDQ off (removes the dead `bq27000-battery`).
- How it works: every 5 s it reads BCC_STS. With VBUS and a battery present and the gauge at
  0-45 degC and <= 4.30 V, it sets CTRL2 `CHGMODE_SW|SW_USBCHRG_EN` and kicks CTRL1 bit 1.
  Otherwise it opens the switch, and resumes 2 degC / 100 mV inside. Two STS misses in a row =
  cable removed. Supply `twl5031-bcc-usb`: `online` and `current_max` (500000) report the
  closed path.
- Plan deviations (rulings in the ledger): **no USB PHY notifier** (mainline
  `phy-twl4030-usb` never calls it), so it polls; no FSM charger detection (it would drive D+/D-
  under our gadget link; NOLO already leaves CTRL2 = 0x03).
- For Task 4: bq2415x reads CURRENT_MAX as mA (500/1800 thresholds), but the ABI is µA, so it
  would take our 500000 as a dedicated charger. Fix bq2415x's units there.
- Build clean, W=1 clean, `dt_binding_check` clean, `dtbs_check` nothing new, checkpatch only
  the usual items. Images `build/zImage-n9-v16`, `-v16-rescue`; modules in `/srv/n9-rootfs`.
- **Hardware check next:** boot v16 (`scripts/wait-nolo.sh build/zImage-n9-v16`),
  then `scripts/bcc-test.sh`. It reads only, except that it unbinds and rebinds the gauge.
  Then the owner unplugs USB for ~15 s and replugs it, and `scripts/bcc-test.sh after` shows the
  journal. Pass: probe closes the path (`online` 1, CTRL2 bit 1), charging continues past 60 s
  (charger reg 0 STAT = 01), unbind opens it within 5 s with a warning, rebind closes it, and
  unplug is noticed within 10 s.

**2026-12-17 17:48-17:53 (hardware, v15 into Debian): the gauge works (Task 2 step 4 passed).**
- The cold-flash loop is gone. The owner thinks the battery was too low: the boot ROM falls back to
  flashing mode (`0421:0106`) and never reaches NOLO. After a Harmattan charge, NOLO came up normally.
  `scripts/boot.sh` exits if 0xFFFF grabs Harmattan's storage mode (`0421:0518`), and its
  "Booted" line prints regardless. `scripts/wait-nolo.sh` acts only on `0421:0105`, so
  use that. Sequence: start the waiter, power off in Harmattan, replug USB.
- `bq27521-0`: voltage 3.825 V, current -193 mA, temperature 29.2 C, capacity 58 %, status
  Discharging, present 1. A later read: sysfs 3.803 V = raw `0x0c` 0x0edb (3803 mV), 56 %.
  `temp` 292 is in range.
- The first probe used Harmattan's bus numbers. Mainline's are i2c-0 = TWL, **i2c-1 = gauge and
  charger**, i2c-2 = sensors. Fixed in `scripts/battery-probe.sh`. Raw reads on the right buses
  (`build/hw/charging-probe-20261217-1750/probe-buses-fixed.log`):
  - i2c-1: 0x55 UU (our driver), 0x6b bq24153 (no driver), **0x60 answers** and has no DT node
    (unknown, look at it later).
  - bq24153 regs 0-6: `02 3a a4 91 a8 0c 47`. Reg 0 fault 010 = sleep mode (no input, as
    expected while the BCC switch is open). Reg 3 0x91 = TI part ID.
  - TWL BCC 0xaa-0xae: `04 03 35 60 01`.
- A second, stale `bq27000-battery` supply (present=0, every read ENODEV) comes from
  omap2plus's HDQ/W1 bq27000. Turn it off in `n9.config` with v16.
- Landscape console: the owner confirmed it reads upright on v15 (`fbcon=rotate:1`).
- About 4 min on v15. Powered off with `systemctl poweroff` at 17:53:43. Journal errors: only
  known items (OneNAND lock spam, BT firmware, `/etc/default/locale`).
- Next: Task 3 (TWL5031 BCC driver, v16).

**2026-12-17 evening: battery plan started (start here).**
- Execution: **inline**, chosen by the owner. Work branch `n9-battery-charging` (project repo);
  kernel commits on `external/linux` branch `n9`. Ledger with rulings:
  `.superpowers/sdd/2026-12-17-n9-battery-charging/progress.md` (gitignored).
- Task 1 code: `i2c-tools` added to `scripts/build-rootfs.sh` (the live NFS root isn't rebuilt;
  `scripts/battery-probe.sh` installs it over NAT). **Ruling:** the Task 1 read-only probe is
  merged into the v15 boot (saves a session; the new gauge driver only reads).
- Task 2 code done: 0012 `bq27xxx` capacity from the monitored battery's OCV table (gauges with
  no SOC register; OCV = V - I*R_int), 0013 N9 DT battery (BV-5JW 1450 mAh, generic 4.2 V
  table, 200 mOhm) + `bq27521` at i2c-2 0x55. LOCAL OneNAND is now **0014**. Gauge built in.
  Build clean, checkpatch only the usual items, `dtbs_check W=1` nothing new. Images
  `build/zImage-n9-v15`, `-v15-rescue`; modules installed in `/srv/n9-rootfs`.
- **Hardware check pending:** `scripts/boot.sh build/zImage-n9-v15`, then
  `scripts/battery-probe.sh` (reads only; log in `build/hw/charging-probe-*`). Pass per the
  plan's Task 2 step 4 + the owner checks the landscape console.
- **First try failed to reach NOLO:** the phone kept coming up in boot-ROM cold-flash mode
  (`0421:0106`); 0xFFFF caught it 29 times, sent only the "OMAP memory boot" message (no
  writes), NOLO (`0421:0105`) never appeared. Cause unknown (the owner is looking at it); log
  `build/hw/v15-boot-*.log`.
- **Second try (17:36-17:38) the same:** 19 cold-flash catches, once `usb_set_altinterface
  failed: Numerical result out of range`, no NOLO. Waiter stopped at 17:38; the phone was still
  showing `0421:0106` on USB. **Start of next session:** the owner gets the phone back to a
  normal state (fully off, Harmattan boots); then try the waiter started only *after* the phone
  is fully off, plugged in once. Untested idea: 0xFFFF answering the ROM on every power-up may
  keep it looping; if so, stop the waiter and see whether the phone reaches NOLO/Harmattan alone.
  Last Harmattan charge: just before 17:31.

**2026-12-17 ~17:10–17:40: landscape console, then battery/charging designed.**
- v14-rescue booted 17:15 (~65 s on v14, powered off 17:16:53 with `poweroff -f`).
  `rotate_all=1` read upright to the owner. Committed in `kernel/n9.config` (not yet built: the
  next build is v15).
- **Battery and charging hardware (corrects the Next steps' old "bq27200"):** bq24153 charger at
  i2c-2 0x6b, **bq27521** gauge at i2c-2 0x55, and the TWL5031 **BCC** (TWL slave 2 = i2c-1 0x4a,
  base 0xAA): a switch between VBUS and the charger, plus a watchdog that must be kicked (CTRL1
  bit 1, self-clearing) every ~5-10 s or it raises the charger's CD pin 10-20 s later. In
  Harmattan the closed BME daemon drives all three from user space over i2c-dev, which is why
  Harmattan's I2C device list (survey) shows neither chip. NOLO locks the charger's safety
  register at 4.20 V / 950 mA. Mainline: `bq2415x_charger` and `bq27xxx` (`ti,bq27521`: voltage,
  current, temperature only, no state of charge); nothing for the BCC.
- Stock kernel: `backups/.../onenand/mtd2-kernel.nanddump` holds OOB (4096 + 128 per page);
  strip it, then the LZO payload at offset 9968 decompresses with `lzop -dc`. It has
  `twl5031_bcc`, `twl5031_chgdet` and `twl4030_madc` built in.
- **Design:** `docs/superpowers/specs/2026-12-17-n9-battery-charging-design.md`.
  **Plan (5 tasks, next session starts at Task 1):**
  `docs/superpowers/plans/2026-12-17-n9-battery-charging.md`. Execution method not chosen yet:
  ask the owner (recommended: inline, one task at a time, since each ends in a short hardware
  session with the owner).
- Reference sources (gitignored): `external/ref/charging/` (Nokia's `twl5031-bcc.c`, the Leste
  patches 0004, 0021, 0022, 0029-0040, 0056, 0060, and the n950-battery-rescue README with the
  BME-traced register values). Upstream sources: github.com/smatkovi/n950-maemo-leste,
  github.com/smatkovi/n950-battery-rescue, nemomobile/kernel-adaptation-n950-n9.
- The Leste repo also has N9 patches worth a look later: 0060 (N9 SDIO WLAN + pyrenees DT),
  0061 (pyrenees panel), 0063 (L2 re-enable), 0021 (TWL5031 watchdog keeps running).
