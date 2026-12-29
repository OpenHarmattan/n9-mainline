# Hardware notes

Findings, measurements and test history for each part of the phone. The short version is in the
[README](../../README.md#what-works), the current state and next steps are in [HANDOFF.md](../HANDOFF.md).

| File | Covers | In old notes |
|---|---|---|
| [boot.md](boot.md) | Booting, rescue system, Debian over NFS, backups, survey of the stock phone | "Phase 0", "1a", "1b" |
| [display.md](display.md) | Panel, console, omapdrm | "Phase 2 display", Next steps 3 |
| [input.md](input.md) | Keys, touchscreen | Next steps 0a, 1 |
| [battery.md](battery.md) | Gauge, charging | Next steps 2 |
| [power.md](power.md) | Idle current, CPU idle and frequency | Next steps 0 |
| [wifi.md](wifi.md) | Wi-Fi | Next steps 1a |
| [bluetooth.md](bluetooth.md) | Bluetooth, plans for sending it upstream | Next steps 1b, "Stage 1", "Stage 2" |
| [audio.md](audio.md) | Speaker, microphone, headphones, plug detection | Next steps 00 |
| [modem.md](modem.md) | Modem, SMS, data, calls | "Modem, part 1", "part 2" |
| [sensors.md](sensors.md) | Light, proximity, magnetic field | Next steps 0b |
| [feedback.md](feedback.md) | Notification LED, vibration | "Feedback work" |

These files and the plans were written while everything was in one `HANDOFF.md`. When they say "Current state"
or "Next steps 1a", use the last column. Old paths: `build/reference/wait-nolo.sh` is now
`scripts/wait-nolo.sh`, and `build/build-dbg.sh` is `scripts/build-dbg.sh`. `build/hw/` holds raw logs on the
developer's PC and is not published.

## What was tested, and on which kernel

This table stops at v46a (2026-12-23). Newer results, such as calls and call sound, are in the files above.

| Works on hardware | Since |
|---|---|
| Modem on, identified and off through oFono, no SIM; off costs no extra current (branch `n9-modem`, not the baseline yet) | v46a, 2026-12-23 (`build/hw/v46a`, `modem-20261223-*`) |
| Headphone plug detection: sound follows the plug both ways, also mid-song and if plugged in at boot; Bluetooth keeps priority | v45a, 2026-12-23 (`build/hw/v45a`, `jack-20261223-*`) |
| White notification LED `white:status`: brightness, timer trigger, LP5521 engine breathing, clean stop, module reload | v41, final v41e 2026-12-23 (`build/hw/led-v41e`) |
| R&D sleep indicators (GPIO 92) off at boot, `debug::sleep` still usable by hand | v41c, 2026-12-22 (`build/hw/led-v41c`) |
| Audio regressions: touch, Wi-Fi (24/25 Mbit/s), battery charging, idle current unchanged by the audio modules | v40, 2026-12-21 |
| PipeWire hands playback to a Bluetooth speaker when it connects and back when it goes | v40, 2026-12-21 (`build/hw/audio-v40-handoff`) |
| Raw ALSA wired headphone playback through capped gain 21; HP_VOL=21 approved at full scale, left/right correct, no loud pop | v38, 2026-12-21 (`build/hw/audio-20261221-201824`) |
| PipeWire wired headphones: `n9-dac33` UCM, Speaker/Headphones default switching, independent card unbind/rebind | v38, 2026-12-21 |
| Headphone amplifier off after a forced reboot during playback, and after a crash once the driver loads (0051); without a driver it stays on | v40, 2026-12-21 (`build/hw/audio-v40-probe`) |
| PipeWire speaker and microphone, fixed UCM gain, playback interruption and reboot | v37a, 2026-12-21 |
| Raw ALSA loudspeaker, built-in stereo microphone, simultaneous playback/capture | v37 + the HiFi format fix (now 0048) hot-loaded (v37a built), 2026-12-20 |
| Boot, rescue initramfs, Debian over NFS, watchdogs, ROM RNG | 2026-12-16 (Phase 1a/1b) |
| Display: console on the built-in panel, blanks after 60 s, landscape | v14 / v15 |
| Battery gauge (bq27521, OCV-based capacity) | v15 |
| USB charging: TWL5031 BCC switch + guard, bq24153 at our limits | v16 / v17 |
| Bluetooth adapter (WL1273, LE firmware), pairing with the PC, power/rfkill cycles, re-probe | v19; clean RX under runtime PM: v20 |
| Bluetooth: lasting bond with the PC, RFCOMM, OBEX push to the phone, LE scan + connect | v20 (Task 5 session A) |
| Bluetooth: GATT read over LE, OBEX phone->host, PAN (bnep0, 0 % loss) | v21 (Task 5 session A) |
| Bluetooth: classic HID keyboard, LE HID keyboard (HoG), A2DP (SBC, clean), HFP signalling (mSBC) | v21 (Task 5 session B) |
| **Bluetooth Stage 1 complete** (summary under Current state) | v21 |
| Bluetooth: automatic recovery from a wedged chip (provoked), unload while wedged in <1 s | v22/v23 (Stage 2 session 1) |
| Bluetooth: LE `pair` during link setup (Finding 1 fix), BLE clicker (HoG), natural wedge recovered, stress (inquiry, power, 20 MB OBEX both ways, 10 min A2DP) | v24 (Stage 2 session 2) |
| Bluetooth: wedge during pure A2DP detected (0031) and recovered (0029) in ~5 s | v25 (Stage 2 session 3, again in session 4) |
| Bluetooth: UART2 without DMA (PIO) at 3.69 Mbaud: A2DP clean by ear, OBEX intact | v25-nodma (session 4; experiment, not the default) |
| Bluetooth: no UART line errors under load with runtime PM `auto` (suspend race fixed, 100 ms autosuspend) | v26 (Stage 2 session 7) |
| Bluetooth input devices cannot power the phone off (udev rule, logind watches only the power key) | rootfs, session 7 |
| **Bluetooth Stage 2 complete** (summary under Current state) | v26 |
| Touchscreen (maXTouch, factory NVM settings): taps within ~23 px, swipes, quiet idle IRQ | v29 (`build/hw/touch-20261219-121020`) |
| Keys: volume up/down (autorepeat, both together), power (powers Debian off) | v32 (`build/hw/keys-20261219-225541`) |

Not yet: A2DP to headphones (MOMENTUM 4 refused pairing), a Bluetooth mouse, SCO voice audio (later phase); telling headsets and
video cables from headphones; the chip wedge's own trigger (unknown; recovered automatically since v22), the
OBEX-push crash (open, see above), touchscreen edge accuracy (Nokia's settings, later),

## Older patch list (up to v40)

The numbers of later patches have changed: `ls kernel/patches/` is the current list.

Patch stack (`kernel/patches/`): 0001-0004 DT basics (BCI off, NOLO/CAL read-only, ramoops,
ROM RNG); 0005-0011 display; 0012-0013 gauge; 0014-0017 TWL5031 BCC; 0018-0022 bq2415x + charger
DT; 0023 `hci_nokia` firmware by chip version, 0024 `hci_sync` tolerate broken LE states, 0025 `hci_nokia` LE states quirk (v19); 0026 8250_omap RTS after EFR, 0027 `hci_nokia` RTS-only runtime PM (v20); 0028 `hci_nokia` bounded TX drain wait + flush on close (v21; fixed and tested on a wedged chip in v23); 0029 `hci_nokia` automatic recovery from a wedged chip (v22); 0030 mgmt: Pair Device on an LE link still in `BT_CONFIG` waits for L2CAP (v24, Finding 1); 0031 `hci_nokia` checks a silent controller with a command (v25); 0032 `hci_nokia` no RTS drop while host-wakeup is high, 0033 `hci_nokia` 100 ms autosuspend (v26); 0034 touchscreen DT node (v28; axes v29); 0035 Wi-Fi DT node (v30); 0036-0038 `wlcore` TX-power and first-join fixes (v32); 0039 magnetometer supplies/matrix (v33); 0040 TWL VDD1/VDD2 scaling (v34); 0041-0044 CORE/PER retention (watchdog idle, thermal clock, DPLL3 locked, unused UARTs/USB host off; v35); 0045 modem held off (v36); 0046-0049 speaker amplifier, microphones and TWL4030 auxiliary devices/initial HiFi format (v37/v37a); 0050 and 0052-0057 TPA6140A2 match, DAC33 binding and OF match, N9 headphone machine driver and DT (v38; suspend ops and 0048/0049 swapped in v39), 0051 `tpa6130a2` shutdown at probe and reboot (v40); **0058 LOCAL** (whole-chip OneNAND read-only,
never upstream, always last). Debug-only, never in the series: `kernel/debug/l3-sdma-dump.patch` (applied
by `scripts/build-dbg.sh`). None sent
upstream yet: the owner adds `Signed-off-by` first.
