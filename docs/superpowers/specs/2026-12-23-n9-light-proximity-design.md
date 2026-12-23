# N9 ambient light and proximity sensor

Approved by the owner on 2026-12-23. Base: v43 = mainline v7.4 + the 71 patches of v42a, branch `n9-v43`.

## Goal

The RM-696's APDS-990x (I2C2 0x39, GPIO 83) gives usable lux and proximity through standard IIO on plain
Debian, with changes fit for upstream. Not in this work: automatic brightness, blanking near the ear, a sensor
daemon setup, Harmattan's `/dev/apds990x0`, sending patches.

## Approaches

1. **Extend mainline `tsl2772` (chosen).** It already lists `avago,apds9900` and `apds9901`, and commit
   9c482946235 removed Nokia's misc driver in its favour. Other users must keep their behaviour.
2. A new IIO driver: cleaner, but duplicates a supported chip.
3. Nokia's misc driver from the reference port: proven on the N9, but its own ABI and removed from mainline.

## Facts

From Nokia's driver and N9 data in `external/linux_mainline_rm696/drivers/misc/apds990x.c`, and v7.4's `tsl2772.c`:

- IDs Nokia accepted: 0x00, 0x04 ("QPDS-T900"), 0x29. `tsl2772` accepts 0x2x for these chips. This phone's ID is unknown.
- N9 glass: GA 41.2194, DF 52, CF1 1, IRF1 1.9102, CF2 0.2140, IRF2 0.3846. The mainline table is for
  GA 1 and other ratios (IRF1 2.23, CF2 0.70, IRF2 1.42), so the glass changes the colour balance as well.
- As `tsl2772` table rows (GA x DF x coefficient x 1000): {2143409, 4094340} and {458689, 824355}. The products
  overflow 32 bits, and the gain trim stops at 4x.
- Default integration is 2.72 ms at gain 1: about 790 lux per count behind this glass.
- Nokia: 50 ms integration, automatic gain (1, 8, 16, 120), IR LED 25 mA, 5 pulses, IR diode, proximity
  threshold 600 with hysteresis 50, supply VAUX1, interrupt active low.
- `tsl2772` measures light and proximity from probe on, and `read_raw` ignores read errors.

## Design

1. **v43 regression first**, on the phone, with the chip ID and revision read over I2C in the same session.
2. **Device tree:** `light-sensor@39`, GPIO 83 falling edge with its pad set, `vdd` = VAUX1, `vddio` = VIO, LED
   25 mA, IR diode. If the ID is not 0x2x, accept that ID for apds9900 in a separate patch.
3. **Glass:** an optional device tree property with the board's lux coefficients, replacing the chip's default table,
   and 64-bit maths. (The approved outline said "glass calibration"; one attenuation factor cannot express it.)
4. **Range:** automatic gain. Only a board with its own coefficients starts at about 50 ms. Writing a gain by hand
   turns automatic gain off, so existing users keep control.
5. **Power:** runtime PM with autosuspend. A read wakes the chip and waits for a valid measurement; an enabled
   event keeps it on. Suspended means measurement and LED off and the supplies released.
6. **Proximity:** raw value, plus threshold events. Near level and thresholds come from tests by hand.
7. **Errors:** failed reads return an error instead of the previous value. Darkness (count 0) reads 0 lux, not the
   previous value, and a coefficient row that overflows gives the maximum, not the other row's lower value. These
   are deliberate fixes for all users of the driver.

Each is its own patch, ahead of the LOCAL patches.

## Verification

- Host tests for the lux maths and gain choice: Nokia's formula as the reference, overflow, saturation, darkness.
- checkpatch, binding check, unchanged DT diagnostics, full patch replay, W=1.
- On the phone with the owner: covered, room light, bright light, a hand near and away, events, reload, 20 fast
  reads, and that the chip suspends when idle. Then touch and LED, which share the bus, and touch the supply.
- The 41x glass figure is Nokia's; without a lux meter only plausibility is checked, against a phone's light meter if
  the owner has one.

Rollback: v42a image and modules. Phone storage stays read-only, RAM boot only.

## Left to the builder

Property name, autosuspend delay, test tooling, patch split and numbering.
