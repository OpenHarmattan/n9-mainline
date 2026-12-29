# Light, proximity and magnetic sensors

Moved from `docs/HANDOFF.md` on 2026-12-29, wording unchanged.

## Light and proximity

**Light and proximity sensor done (2026-12-23).** [Design](../superpowers/specs/2026-12-23-n9-light-proximity-design.md), approved; [plan](../superpowers/plans/2026-12-23-n9-light-proximity.md), approved, run inline.
- **Task 1 done, v43 on the phone 2026-12-23** (Debian #52, RAM boot, eMMC read-only, 29 of 29 backup files verified). Patch replay matches, no new DT diagnostics, kernel log as on v42a apart from versions and addresses, no failed units. LED, two quiet speaker tones, a 26 ms vibration pulse, Wi-Fi (associated in 3 s, 0 of 20 pings lost) pass; Bluetooth controller powered; `ak8975` probes. Throughput not measured (PC not on the hotspot).
- Touch: three squares within 25 px and both swipes; top left and bottom right logged no taps, only the 2 interrupts of opening the device, as the top left square did on v29 and v40. The driver is unchanged since rc7. The owner uses touch without problems and accepts it: do not chase.
- Sensor ID with `scripts/apds-id.sh`: 0x29, revision 0x01, three equal reads, no ID patch needed. The sensor is on I2C2 = `i2c-1` in Linux. Logs `build/hw/v43/`, `apds-id-20261223-162728/`, `led-20261223-163244/`, `audio-20261223-163516/`, `vibra-20261223-163658-pulse/`, `touch-20261223-163728/`, `wifi-v43/`.
- For regressions use `scripts/audio-test.sh quick` (two tones, about a minute). `speaker` is the 15 minute gain calibration.
- **v44** (kernel `n9-v44`, #53). Patches 0070-0078 extend mainline `tsl2772`, 0079 adds the DT node, LOCAL now 0080-0081. Fixes for every board: read errors are returned, darkness reads 0 lux, 64-bit lux maths (a negative equation used to read as very bright), locking, and reads wait for a valid measurement. New: `amstaos,lux-coefficients` (1 to 5 rows), automatic gain for boards that have it, runtime PM. Replay matches, DT diagnostics as on v43, checkpatch (without sign-off) and W=1 clean.
- Host tests: `python3 -I scripts/test_tsl2772.py` compiles the whole driver against a mock kernel and a simulated chip (`scripts/tsl2772-host/`).
- **Phone, all passed** with `scripts/als-test.sh` (modes in its header). Lux: covered 0, room 212-228, strong lamp at 2 m 807, torch up to 5087. Gain went 8, 120, 16 and back with matching lux. Not checked against a lux meter, and sunlight not tried. Proximity: clear 298-398 (one 678), hand at 10 cm 402-480, 5 cm 629-716, 2 cm and touching 1023 (full scale), torch at 5 cm up to 518, so Nokia's strong light rule was not needed.
- **Thresholds: near above 800, far below 600**, 12 of 12 near and far events. The chip reports values outside a window and repeats while they stay outside, so user space must move the window after each event, as `event()` in `scripts/als_test.py` does.
- Suspends ~2.5 s after the last read, stays on with an event enabled, reloads idle and armed. VAUX1 stays on while the touchscreen is bound. Current saving not measured.
- Next to it: touch still interrupts with the sensor active and suspended, LED brightness writes work. The full `led-test.sh` was not run on v44. A shortened blink check failed at selecting the timer trigger, most likely because `ledtrig-timer` was not loaded (not confirmed). The LED code is the same as on v43.
- `in_intensity0_calibscale` shows the gain of the next measurement, which can differ from that of the raw count just read. Use the lux value.
- Logs `build/hw/v44/`, `build/hw/als-20261223-17*`. The first `bright` run was stopped by the owner with Ctrl-C.
- **Back to v43:** `mv build/modules build/modules-v44-old; cp -a build/modules-v43 build/modules; scripts/build-rootfs.sh modules`, then boot `build/zImage-n9-v43`. v43 and v44 share the release name `7.4.0-n9+`.
- `scripts/upstream-series.sh` still uses v7.4-rc7 for the deferred upstream branches.

## Magnetometer

**Magnetometer: done (2026-12-19, v33, branch `n9-magnetometer`, merged into `main`).** AK8975, i2c3 0x0f = `2-000f`, IIO device
named `2-000f`. Patch 0039 adds `vdd-supply` = `vaux1`, `vid-supply` = `vio` and Nokia's mount matrix;
`CONFIG_AK8975=m` pinned. Modules are unchanged from v32. The ak8975 schema check is clean for the node.
`scripts/mag-test.sh start` / `stop DIR` (`build/hw/mag-20261219-230733/`):
- 25 samples/s over sysfs, 0 bad of 3805, noise ~1 uT per axis, ~0.35 uT per count; polled (no DRDY GPIO);
- signs: +z, -z, +y, -y and right edge up (+x) all read as the IIO convention wants, so the matrix is right
  as it is. Left edge up was only held tilted (x +35 but y +40 uT), so it did not count by itself; x is
  also fixed by y and z, the matrix being a proper rotation;
- field 53 uT by sphere fit (~50 expected), but the fit is rough: residual 10 uT, and screen down read
  76 uT. Probably something magnetic nearby; not checked;
- **hard-iron offset ~150 uT** (x 118, y 6, z 90 in the phone's frame), about three times the Earth's field:
  a compass needs calibration in userspace. Whether Harmattan saw the same offset was not checked;
- power: the chip suspends between reads. With the touchscreen unbound, VAUX1 really turns off and 50/50
  reads from cold match the powered ones, so the driver's 500 us wait is enough (Nokia's waited 50 ms).
