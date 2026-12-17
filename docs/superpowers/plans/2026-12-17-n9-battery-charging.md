# N9 Battery Reporting and Charging Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Debian on our mainline kernel reports the N9's battery and charges it from USB, within
hard limits, with upstreamable patches of our own.

**Architecture:** The bq27521 gauge (mainline `bq27xxx`) gets a DT node and an OCV-based state of
charge. A new `twl5031_bcc` power-supply driver closes the TWL5031's VBUS-to-charger switch on
VBUS, kicks the BCC watchdog every 5 s, and opens the switch when the battery leaves its limits.
The bq24153 (mainline `bq2415x`) follows it through `ti,usb-charger-detection`, with two chip
fixes (LOW_CHG, safety register).

**Tech Stack:** Linux v7.4-rc7 tree in `external/linux` (branch `n9`, patches exported to
`kernel/patches/`), DT, the Debian 13 build container (`scripts/dev.sh`), the phone over USB
ECM + NFS root.

**Spec:** `docs/superpowers/specs/2026-12-17-n9-battery-charging-design.md`

## Global Constraints

- RAM-boot only (`scripts/boot.sh`); never write OneNAND or eMMC (safety rules 1, 2, 5).
- Charging limits: input 500 mA, regulation 4.20 V, charge 650 mA, termination 100 mA.
- Guard: no charging outside 0-45 degC battery temperature or above 4300 mV battery voltage.
- BCC watchdog kick every 5 s while the charge path is closed (CTRL1 = BCC offset 0x00, bit 1,
  self-clearing). BCC block = TWL slave 2 (0x4a) base 0xAA; CTRL2 0x01, STS 0x02,
  USB_CHRG_CTRL1 0x03 (bit values: `external/ref/charging/twl5031-bcc.c` lines 43-73).
- Our own code and authorship. Commit messages credit the sources as "based on findings by
  Sebastian Matkovich (n950-maemo-leste)" and "Nokia's twl5031-bcc.c (Harmattan 2.6.32)"; no
  code copied from the Leste patches. No `Signed-off-by` (the owner adds it).
- Hardware sessions are short, with the owner present; power the phone off right after.
  No charge longer than ~10 min unless the owner asks.
- Every kernel change: `scripts/dev.sh scripts/build-kernel.sh`, checkpatch clean except the
  missing `Signed-off-by`, `dtbs_check W=1` with no new warnings for DT changes, re-export the
  patch stack (LOCAL OneNAND patch stays last), `scripts/build-rootfs.sh modules` before a
  Debian boot.
- Reference material (gitignored): `external/ref/charging/` (Nokia driver, Leste patches,
  rescue README).

## Review Focus

1. Booting with the cable already in (always the case here: the phone boots over USB). No VBUS
   notifier event fires, so the BCC driver must check `BCC_STS` at probe and close the switch.
   Test in Task 3, step "probe with VBUS present".
2. The USB gadget link (our SSH and NFS root) must survive charger detection. Do not suspend
   the PHY (Nokia's driver did). Test in Task 3: SSH stays up across detection.
3. The gauge missing or not yet probed when the BCC probes: the BCC must defer, never charge
   unguarded. Test in Task 3: unbind bq27xxx → switch opens within one kick.
4. Cable pulled without a PHY event (seen on the N950): two kicks with no `USB_P_STS` count as
   removal. Test in Task 3: unplug → `online` = 0 within 10 s.
5. The bq24153 timers resetting LOW_CHG and VOREG after its 32 s timeout. Test in Task 4:
   after >60 s of charging, register 5 bit 5 is still 0 and register 2 still reads 4.20 V.

---

### Task 1: Read-only probe of the charger and gauge on the N9

**Files:**
- Modify: `scripts/build-rootfs.sh` (add `i2c-tools` to `--include`)
- Modify: `docs/HANDOFF.md` (findings)
- Create: `build/hw/charging-probe-<date>/` (logs, gitignored)

- [ ] **Step 1:** Add `i2c-tools` to the `--include` list in `scripts/build-rootfs.sh`. For the live
  root, install it on the phone in step 2's session: `apt install i2c-tools` (NAT works).
- [ ] **Step 2:** Boot v14 Debian (`scripts/boot.sh build/zImage-n9-v14`), owner power-cycles.
- [ ] **Step 3:** Reads only, saved to the log dir:
  `i2cdetect -y -r 2 0x50 0x6f` (expect UU or 55 and 6b);
  gauge words `i2cget -y 2 0x55 0x0c w` (mV), `0x0e w` (signed mA), `0x0a w` (0.1 K), `0x08 w`;
  charger `i2cget -y 2 0x6b R` for R = 0..6; BCC `i2cget -f -y 1 0x4a R` for R = 0xaa..0xae
  (`-f`: the TWL driver owns 0x4a; reads only).
  Expected: voltage 3500-4200, temperature 2730-3230, bq24153 reg 3 vendor/part ID, reg 6
  = 0x40 (NOLO's lock), BCC STS 0xAC/0xBC-like with `USB_P_STS` set.
- [ ] **Step 4:** `systemctl poweroff`. Record findings and the rootfs change in
  `docs/HANDOFF.md`; correct the "bq27200" line in Next steps. Commit both files.

### Task 2: Battery reporting (gauge node, OCV state of charge)

**Files:**
- Modify: `external/linux/arch/arm/boot/dts/ti/omap/omap3-n9.dts` (`&i2c2`: `bq27521@55`; root:
  `battery` node)
- Modify: `external/linux/drivers/power/supply/bq27xxx_battery.c`
- Modify: `kernel/n9.config` (`CONFIG_BATTERY_BQ27XXX=y`, `_I2C=y`: the BCC guard needs it early)

**Interfaces:**
- Produces: power supply `bq27521-0` with VOLTAGE_NOW, CURRENT_NOW, TEMP, STATUS, CAPACITY;
  DT label `bq27521` (Task 3 references it as `ti,fuel-gauge`) and `battery`.

- [ ] **Step 1: DT.** `battery: battery { compatible = "simple-battery"; device-chemistry =
  "lithium-ion"; charge-full-design-microamp-hours = <1450000>; voltage-max-design-microvolt =
  <4200000>; factory-internal-resistance-micro-ohms = <200000>; ocv-capacity-celsius = <25>;
  ocv-capacity-table-0 = ` the 31-point table from
  `arch/arm64/boot/dts/qcom/msm8916-gplus-fl8005a.dts` lines 37-46 `; operating-range-celsius =
  <0 45>; };` and `bq27521: fuel-gauge@55 { compatible = "ti,bq27521"; reg = <0x55>;
  monitored-battery = <&battery>; };`
- [ ] **Step 2: bq27xxx.** For a chip whose `BQ27XXX_REG_SOC` is `INVALID_REG_ADDR`, when
  `power_supply_get_battery_info()` gives an OCV table: report CAPACITY as
  `power_supply_batinfo_ocv2cap(info, uV - uA * R_int / 1e6, 25)` with R_int =
  `factory_internal_resistance_uohm`, clamped 0-100; add CAPACITY to `bq27521_props` only in that
  case (a separate props array chosen at probe). No smoothing, no capacity-level logic (YAGNI).
  Skip `bq27xxx_battery_settings()`'s "data memory update not supported" warning for chips
  without dm_regs when only the OCV table is used.
- [ ] **Step 3: Build** v15 (also carries `fbcon=rotate:1`): `scripts/dev.sh
  scripts/build-kernel.sh`, `cp build/zImage-n9 build/zImage-n9-v15`, `cp build/zImage-n9-rescue
  build/zImage-n9-v15-rescue`, `scripts/build-rootfs.sh modules`. checkpatch and dtbs_check per
  Global Constraints. Expected: no new dtbs_check warnings.
- [ ] **Step 4: Hardware.** Boot v15 Debian. Pass: `/sys/class/power_supply/bq27521-0/` exists,
  `voltage_now` matches Task 1's gauge read within 20 mV, `capacity` 0-100 and plausible for the
  voltage, `temp` 0-450, `status` "Discharging" or "Not charging"; console upright in landscape
  (owner). Power off.
- [ ] **Step 5: Commit** two patches (DT; bq27xxx) on branch `n9`, re-export, commit
  `kernel/patches/` + `kernel/n9.config`.

### Task 3: TWL5031 BCC driver (switch, watchdog kick, guard)

**Files:**
- Modify: `external/linux/drivers/mfd/twl-core.c`, `include/linux/mfd/twl.h`
  (`TWL5031_MODULE_BCC` → slave 2, base `0x00AA`)
- Create: `external/linux/drivers/power/supply/twl5031_bcc.c`; Kconfig `CHARGER_TWL5031_BCC`
  (depends on `TWL4030_CORE && USB_PHY && OF`), Makefile
- Create: `external/linux/Documentation/devicetree/bindings/power/supply/ti,twl5031-bcc.yaml`
- Modify: `omap3-n950-n9.dtsi` (`&twl { twl_bcc: bcc { compatible = "ti,twl5031-bcc"; usb-phy =
  <&usb2_phy>; }; }`), `omap3-n9.dts` (`&twl_bcc { ti,fuel-gauge = <&bq27521>; }`)
- Modify: `kernel/n9.config` (`CONFIG_CHARGER_TWL5031_BCC=y`)

**Interfaces:**
- Consumes: `bq27521-0` via `power_supply_get_by_phandle(np, "ti,fuel-gauge")`.
- Produces: power supply `twl5031-bcc-usb`, type USB, props ONLINE, CURRENT_MAX (500000 uA
  when online, else 0); DT label `twl_bcc` (Task 4's `ti,usb-charger-detection`).

- [ ] **Step 1: Driver.** Probe: get the gauge (`-EPROBE_DEFER` if absent), the PHY
  (`devm_usb_get_phy_by_phandle(dev, "usb-phy", 0)`), register the notifier and the psy, then run
  `bcc_update()` once. `bcc_update()` reads `BCC_STS`; with `USB_P_STS` and battery presence and
  the guard passing, it runs Nokia's FSM sequence (`twl5031-bcc.c` `twl5031_bcc_psy_fsm_detect`,
  lines 238-321) **without** `usb_phy_set_suspend()` and without DCD, treats 100 mA and 500 mA
  results alike, and sets `SW_CHRG_DET | SW_USBCHRG_EN | CHGMODE_SW` in CTRL2; otherwise it
  clears `SW_USBCHRG_EN`. A delayed work every 5000 ms while closed: kick (CTRL1 bit 1), re-read
  STS (two misses of `USB_P_STS` = removal), re-check the guard (gauge TEMP in 0..450 deci-degC,
  VOLTAGE_NOW <= 4300000 uV; a failed gauge read counts as a failure). On a guard failure: open
  the switch, `dev_warn` once with the reading, retry closing only after the reading is back
  inside by 2 degC / 100 mV. Notifier: USB_EVENT_VBUS/NONE schedule `bcc_update()`.
  Remove: open the switch.
- [ ] **Step 2: Binding + DT.** YAML with `compatible`, `usb-phy`, `ti,fuel-gauge`; example.
  `dt_binding_check` on it and `dtbs_check W=1`: no new warnings.
- [ ] **Step 3: Build** v16 per Global Constraints.
- [ ] **Step 4: Hardware, no bq24153 driver yet** (charger at power-on defaults: 100 mA input,
  LOW_CHG cap). Owner present. Checks, each logged:
  probe with VBUS present → `online` = 1, CTRL2 has bit 1 set, bq24153 reg 0 status bits = 01
  (charging), gauge `current_now` > 0 after 30 s and still > 0 after 60 s (the kick works);
  SSH stayed up throughout; `echo -n 2-0055 > .../bq27xxx-battery/unbind` → switch open within
  5 s and a warning logged, rebind → closes again; owner unplugs USB → (phone runs on battery;
  SSH and the NFS root freeze until replug, the hard mount resumes) replug → reads after reconnect show `online` 1 again and the journal shows the
  removal within 10 s. Power off.
- [ ] **Step 5: Commit** three patches (twl-core id; binding; driver) and the DT patch, re-export,
  commit.

### Task 4: bq24153 at our limits

**Files:**
- Modify: `external/linux/drivers/power/supply/bq2415x_charger.c`
- Modify: `omap3-n9.dts` (`&i2c2`: `bq24153: charger@6b { compatible = "ti,bq24153"; reg =
  <0x6b>; ti,current-limit = <500>; ti,weak-battery-voltage = <3400>;
  ti,battery-regulation-voltage = <4200>; ti,charge-current = <650>; ti,termination-current =
  <100>; ti,resistor-sense = <68>; ti,usb-charger-detection = <&twl_bcc>; };` and
  `power-supplies = <&bq24153>;` on the gauge)
- Modify: `kernel/n9.config` (`CONFIG_CHARGER_BQ2415X=y`)

- [ ] **Step 1: Safety register.** At probe, before any other write, write register 6 with
  VMREG/VMCHRG matching `battery-regulation-voltage` and `charge-current` (only for
  bq24153/155/156/158, which have it); read it back and `dev_warn` with the value if it did not
  take (NOLO locks it: expected on the N9, where 0x40 = 4.20 V / 950 mA already covers our limits).
- [ ] **Step 2: LOW_CHG.** Clear register 5 bit 5 in the init defaults and on every timer tick,
  only when `resistor-sense` is set; also re-assert VOREG on each tick (Review Focus 5).
- [ ] **Step 3: Build** v17 per Global Constraints.
- [ ] **Step 4: Hardware**, owner present, ~5 min charge: `bq24153-0/` `status` "Charging",
  gauge `current_now` 250-700 mA into the battery, register 5 bit 5 = 0 and register 2 = 4.20 V
  after > 60 s, battery temperature rising < 5 degC, unplug → charging stops. Power off.
- [ ] **Step 5: Commit** two bq2415x patches and the DT patch, re-export, commit. Update
  `docs/HANDOFF.md`: charging status, the long-charge test still pending the owner's go, safety
  rule 2 unchanged.

### Task 5: Handoff and next plan

- [ ] **Step 1:** HANDOFF: Phase 2 battery/charging status, landscape console done, Bluetooth
  next (`nokia/ti1273.bin`, `hci_nokia`); its own design/plan when we start it. Commit.
