# N9 battery reporting and charging: design

Approved by the owner on 2026-12-17.

## Intent

Debian on our kernel charges the N9 and reports its battery, so the phone no longer goes back to
Harmattan to charge, and safety rule 2 (stock kernel flashed, RAM-boot only) can be revisited
later. Patches are written to go upstream. Bluetooth follows this work.

## Hardware (found 2026-12-17)

- **Charger:** TI bq24153 at i2c-2 0x6b. Mainline driver: `bq2415x_charger` (`ti,bq24153`).
- **Gauge:** TI bq27521 at i2c-2 0x55. Mainline driver: `bq27xxx_battery`. Voltage, current and
  temperature registers work, but state of charge and capacity hold placeholders unless the
  gauge is configured; Harmattan's BME did its own bookkeeping.
- **TWL5031 BCC** (battery charge control, 0xAA on TWL slave 2, i2c-1 0x4a): a switch between
  VBUS and the charger (`SW_USBCHRG_EN`), closed after the chip's USB charger detection, and a
  watchdog that must be kicked (bit 1 of CTRL1, self-clearing) about every 5-10 s. Without the
  kick the BCC raises the charger's CD pin 10-20 s later and charging stops. Not in mainline.
- NOLO locks the charger's safety register at power-on (4.20 V, 950 mA ceiling).
- Harmattan's I2C device list shows neither chip: BME drives them from user space via i2c-dev.
  The research table's "bq24153" row was right; the handoff's "bq27200" was wrong.

Sources: Nokia's `drivers/power/twl5031-bcc.c` (Harmattan 2.6.32, GPL-2.0,
nemomobile/kernel-adaptation-n950-n9); Sebastian Matkovich's N950 Maemo Leste patches 0029-0040
and 0056 (github.com/smatkovi/n950-maemo-leste) and n950-battery-rescue (register values traced
from BME on an N9); Pavel Machek's 2017 linux-arm-kernel thread "Battery charging, battery
status on Nokia N9, N950".

## Goals

1. `/sys/class/power_supply` shows the battery: voltage, current, temperature, a state of
   charge, and charging/discharging status.
2. A USB cable charges the battery under Debian, unattended, within safe limits.
3. Every patch upstreamable: our own code and our own authorship.

## Non-goals (for now)

- Dedicated-charger (DCP/CDP) detection and input currents above 500 mA.
- 4.35 V charging for the 3.8 V cell (NOLO locks 4.20 V anyway).
- UPower/desktop integration beyond what the sysfs class gives.
- Flashing our kernel (safety rule 2 stays until charging is proven over many sessions).

## Anti-goals

- Charging with no temperature or voltage guard.
- Any write to OneNAND or eMMC.
- Long unattended charge tests the owner has not asked for (OLED burn-in, battery risk).

## Approaches

1. **Carry the Leste series as-is**, with its authorship. Fastest, but it is someone else's
   unfinished N950 code with debug knobs, and upstream would need the author's Signed-off-by,
   which the owner cannot get.
2. **Our own rewrite, using the Leste findings and Nokia's GPL driver as reference** (chosen by
   the owner). Credit the findings in commit messages; the code is written fresh, minimal and
   upstream-shaped.
3. **User-space charge loop** (like n950-battery-rescue, i2c-dev from a systemd service). No
   kernel work, but it fights the kernel drivers, has no upstream path and fails when user space
   does.

## Design

Steps, each one ends on the phone (short supervised sessions, owner present):

1. **Read-only probe.** One Debian boot, `i2cget` only: both chips answer on the N9; read the
   gauge's voltage, current and temperature and the charger's registers (safety register
   included). No writes.
2. **Battery reporting.** DT node for the bq27521 with a `monitored-battery` (4.20 V Li-ion OCV
   table, charge limits); a bq27xxx change that derives a state of charge from the OCV table
   for gauges without one. Harmless: nothing that charges.
3. **Charging.**
   - New `twl5031_bcc` power-supply driver (TWL module id for the BCC block in twl-core): on
     VBUS from the USB PHY notifier, run detection, close the switch, kick the watchdog every
     5 s while online, re-check VBUS on each kick, open the switch on removal. Publishes a USB
     supply with CURRENT_MAX 500 mA.
   - bq24153 DT node fed by it (`ti,usb-charger-detection`): 500 mA input, 4.20 V, 650 mA
     charge, 100 mA termination, sense resistor per the N900/N950 (68 mOhm, to be confirmed
     against the measured current).
   - bq2415x fixes: clear LOW_CHG at init and on each timer tick; write the safety register
     (VMREG/VMCHRG) to our limits before anything else at probe, and log if it is locked.
   - **Guard:** charging stops outside 0-45 degC or above 4.30 V, from the gauge's readings.
     Where it lives (bq2415x via the monitored battery, or the BCC driver opening the switch) is
     the builder's call, but it must be in the kernel.
4. **Test:** plug in, confirm current into the battery, the kick keeps charging past 30 s, and
   unplug stops it. Longer charges only when the owner asks.
5. Then Bluetooth (`nokia/ti1273.bin`, `hci_nokia`).

Builds stay RAM-boot only (safety rule 2). The phone is charged in Harmattan before sessions until
step 4 passes.
