# N9 light and proximity sensor implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [x]`) syntax for tracking.

**Goal:** Usable lux and proximity from the N9's APDS-990x through standard IIO on Debian.

**Architecture:** Verify the v7.4 rebase (v43) on the phone first. Then extend mainline `tsl2772` in small patches (fixes, board coefficients, automatic gain, runtime PM), add the N9 device tree node, and ship it as v44.

**Tech Stack:** Linux v7.4, IIO, runtime PM, OMAP3 device tree, Python 3 host tests that compile the real driver functions, Debian 13 armhf.

**Spec:** [Approved design](../specs/2026-12-23-n9-light-proximity-design.md)

## Global Constraints

- Follow the safety rules in docs/HANDOFF.md: verified backups, RAM boot only, OneNAND and eMMC read-only, matching modules. No push, no upstream submission.
- Phone steps need the owner present. Logs go to `build/hw/`. End powered off with no boot waiter. Keep display sessions short.
- Kernel work on branch `n9-v44` from `n9-v43~2`; cherry-pick the two LOCAL patches (0070, 0071) back last. No Signed-off-by from an AI and no AI co-author tag on kernel patches.
- Boards without the new property keep the current defaults (2.72 ms, gain 1, manual gain) and lux results, except the three deliberate fixes in the spec.
- IR LED 25 mA. Never write to the sensor in Task 1.

## Review Focus

1. Going from light to complete darkness: lux falls to 0 instead of sticking at the old value (Task 2).
2. Very bright light: 65535, never a smaller or wrapped number (Task 2).
3. Reading right after idle: a fresh value, not the one from before suspend (Task 4).
4. A gain change while a light event is armed would shift its raw threshold: automatic gain holds still then (Task 3).
5. Strong light on the proximity diode can look like a near object, as Nokia's driver notes: checked with a lamp (Task 6).

### Task 1: v43 on the phone, and the chip ID

**Files:** Create `scripts/apds-id.sh`. Modify `docs/HANDOFF.md`.

**Interfaces:** Produces the ID byte (register 0x12) and revision (0x11), used by Task 5.

- [x] Check that `build/feedback-v43/build.log` ended without errors or new warnings. Save `build/zImage-n9-v43{,-rescue}` and `build/modules-v43`; record hashes in `build/feedback-v43/`. Verify that `build/modules-v42a` still matches its recorded hashes.
- [x] Run the full patch replay against v7.4 and compare the tree with `n9-v43`. Run the DT diagnostics on v42 and v43; expect no new ones.
- [x] Phone off: `scripts/build-rootfs.sh modules`.
- [x] Write `scripts/apds-id.sh`: over SSH, hold VAUX1 on through the touchscreen already using it, then only `i2cget -y 1 0x39 0x92 b` (ID) and `0x91` (revision). Before running it, confirm the bus number from `/sys/bus/i2c/devices` (mainline numbers are 0-based) and that nothing is bound at 0x39.
- [x] Boot v43 Debian. Check `uname -r` = `7.4.0-n9+`, eMMC read-only, no failed units beyond v42a's, dmesg compared with v42a's.
- [x] Regression with the owner: `led-test.sh`, `audio-test.sh speaker` at low level, `vibra-test.sh pulse`, touch, Wi-Fi association and ping, Bluetooth controller up. Note whether `ak8975` probes.
- [x] Run `apds-id.sh`, power off, record in HANDOFF, commit. If v43 regresses, stop here and debug that first.

### Task 2: driver fixes and board coefficients

**Files:** Modify `drivers/iio/light/tsl2772.c`, `Documentation/devicetree/bindings/iio/light/tsl2772.yaml`. Create `scripts/test_tsl2772.py` (the routine-extraction pattern of `scripts/test_led_registers.py`).

**Interfaces:** Produces
- `static int tsl2772_calc_lux(const struct tsl2772_lux *table, u16 ch0, u16 ch1, u32 gain_time_scale, int trim)`, returning 0..65535
- `bool board_lux` in `struct tsl2772_chip`, true when the property was used
- DT property `amstaos,lux-coefficients`: uint32 matrix, 1 to 8 rows of `<ch0 ch1>`, times 1000

- [x] Write failing tests. With N9 rows {2143409, 4094339}, {458689, 824355}, scale 48960 x 8, trim 1000:

```
calc(1000, 300) == 2336      # Nokia's formula, row 1
calc(0, 0) == 0
calc(100, 200) == 0          # both rows negative
calc(5000, 0) == 65535       # scale 48960 x 1: row 1 overflows, row 2 does not
```

  Also: with the mainline apds9900 table, 1000 random inputs that don't overflow 32 bits match the old formula exactly.
- [x] Run `python3 -I scripts/test_tsl2772.py`; expect failure because `tsl2772_calc_lux` is missing.
- [x] Commit separately in the kernel, tests passing after each: (a) `read_raw` returns errors from lux and proximity reads; (b) count 0 gives 0 lux; (c) `tsl2772_calc_lux` with `s64`/`div_s64`, dividing before applying the trim as now, an overflowing row giving 65535; (d) the binding; (e) parsing the property, rejecting an odd count, a zero ch0 or more than 8 rows with a probe error.
- [x] Test for (a) with a mock bus: a failed status read makes `read_raw` return that error for lux, intensity and proximity. Test for (b): a light reading followed by count 0 gives 0.
- [x] Run dt_binding_check for this schema with one valid example and one invalid (a 9-row table), checkpatch, and a W=1 build of the driver.

### Task 3: automatic gain

**Files:** Modify `drivers/iio/light/tsl2772.c`, `scripts/test_tsl2772.py`.

**Interfaces:** Consumes `board_lux`. Produces `static bool tsl2772_next_gain(u16 ch0, u16 saturation, int *gain)`, updating the gain index 0..3 and returning false when the reading must be repeated; `bool auto_gain` in the chip structure.

- [x] Write failing tests, saturation 13824:

```
(13824, 3) -> gain 1, repeat     (13824, 0) -> gain 0, valid
(9300, 2)  -> gain 1, valid      (5000, 2)  -> gain 2, valid
(99, 1)    -> gain 2, valid      (24, 1)    -> gain 3, repeat
(24, 3)    -> gain 3, valid
```

- [x] Implement. Step down above two thirds of saturation (9216). With `board_lux`: start at `als_time` 238 (18 steps, 48.96 ms), gain index 1, `auto_gain` true.
- [x] A lux read repeats at most 3 times. A gain change goes through chip off and on, then waits for a valid measurement, so no old value is used. The wait polls STATUS every 5 ms, up to integration time + 50 ms, then `-ETIMEDOUT`.
- [x] Writing the light calibscale clears `auto_gain`. While the light event is enabled the gain is not changed. Mock-bus tests for both, and for the timeout.
- [x] Run all host tests, checkpatch, W=1. Commit in the kernel.

### Task 4: runtime power management

**Files:** Modify `drivers/iio/light/tsl2772.c`, `scripts/test_tsl2772.py`.

**Interfaces:** Consumes the valid-measurement wait of Task 3. Produces runtime suspend and resume callbacks, autosuspend 2000 ms.

- [x] Suspend: disable the interrupt, chip off, supplies off. Resume: supplies on, existing 10–28 ms wait, chip on with all registers rewritten, interrupt on. The threaded handler makes no runtime PM calls, since suspend waits for it.
- [x] Reads, calibration and settings that need the chip hold a runtime PM reference; settings changed while suspended are only stored. Enabling an event takes one reference per event, disabling drops it, repeating the same value changes nothing. System sleep uses `pm_runtime_force_suspend/resume`.
- [x] Mock tests: a read after suspend returns the new count, not the old; enabling an event twice and disabling it once leaves zero references; a failed resume leaves the supplies balanced; probe failure after enabling does too.
- [x] Run all host tests, checkpatch, W=1. Commit in the kernel.

### Task 5: device tree, configuration, v44

**Files:** Modify `arch/arm/boot/dts/ti/omap/omap3-n9.dts`, `kernel/n9.config` (`CONFIG_TSL2772=m`), `kernel/patches/`. If needed, `tsl2772_device_id_verif()`.

- [x] If Task 1's ID is outside 0x20–0x2f but one Nokia accepted (0x00, 0x04), add a patch accepting exactly that ID for `apds9900`. Any other ID: stop and ask.
- [x] Add to `&i2c2`, with a pad group `OMAP3_CORE1_IOPAD(0x20f6, PIN_INPUT_PULLUP | MUX_MODE4)`:

```
light-sensor@39 {
	compatible = "avago,apds9900";
	reg = <0x39>;
	interrupts-extended = <&gpio3 19 IRQ_TYPE_EDGE_FALLING>; /* gpio 83 */
	vdd-supply = <&vaux1>;
	vddio-supply = <&vio>;
	led-max-microamp = <25000>;
	amstaos,proximity-diodes = <1>;
	amstaos,lux-coefficients = <2143409 4094339>, <458689 824355>;
};
```

- [x] Put the LOCAL patches last, export, replay against v7.4 and compare trees. DT diagnostics: none new against v43.
- [x] Build both images and modules, save as `-v44` with hashes, install the modules with the phone off. Commit the project branch.

### Task 6: phone acceptance

Done 2026-12-23. The full `led-test.sh` was not run on v44, see HANDOFF.

**Files:** Create `scripts/als-test.sh` (modes `info`, `light`, `prox`, `event`, `idle`, `reload`). Modify `docs/HANDOFF.md`.

- [x] Write the script so that interruption or SSH loss disables both events. ShellCheck clean.
- [x] Boot v44. `info`: driver bound, no errors, coefficients and 0.048960 s integration as set.
- [x] `light`, owner moving the phone: covered (near 0), room, close to a lamp, covered again. Values rise and fall with the light and settle within 3 readings. Compare with a light meter app if the owner has one.
- [x] `prox`: 10 s each clear, hand at about 10, 5 and 2 cm, touching, then a lamp close without a hand. Choose near and far thresholds from the gap, with at least a quarter of the gap as hysteresis. If the lamp reads as near, add Nokia's rule (light channel at full scale means no proximity) as its own tested patch and repeat.
- [x] `event`: near and far each give events. 20 fast reads give no errors.
- [x] `idle`: `runtime_status` is suspended within 5 s of the last read, active while an event is enabled, suspended again afterwards.
- [x] `reload` twice, idle and with an event armed. Then touch and `led-test.sh`. No new I2C errors in dmesg.
- [x] Power off, confirm USB is gone and no waiter runs. Update HANDOFF: results, thresholds, rollback, and correct the "new IIO driver" notes there and in the research doc. Commit.
