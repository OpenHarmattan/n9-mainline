# Keys and touchscreen

Moved from `docs/HANDOFF.md` on 2026-12-29, wording unchanged.

**Keys: done (2026-12-19, v32, branch `n9-keys`).** Mainline's DT and drivers work as they are; both
options are now pinned in `kernel/n9.config` (no rebuild: the config already had them).
`scripts/keys-test.sh start` / `stop DIR` logs both devices with the power key inhibited. Results:
- volume: 3/3 short presses each, up/down not swapped (upright portrait), holds autorepeat, both keys
  together are seen and released; 0 key IRQs in 10 s idle;
- power: 2 of 3 short presses seen, one 1.85 s hold seen; 6 IRQs for 6 edges, so the missed click never
  reached the chip. The owner says this unit's power button is worn: do not chase missed presses;
- one press without the inhibitor: the phone turned off (owner) and left USB and the network.
  Orderly shutdown seen by the owner on the panel (systemd stopping its services). The journal was not
  read: `journalctl -D` on the host skipped the live `system.journal` (EAGAIN; needs sudo, and most
  likely a copy, if a later session wants it).
- For the owner later: what a short power press should do once there is a UI (blank the display rather
  than power off).
**Touchscreen: done on factory settings (2026-12-19, kernel v29, branch `n9-touchscreen`,
merged into `main`).** Design `docs/superpowers/specs/2026-12-19-n9-touchscreen-design.md`, plan
`docs/superpowers/plans/2026-12-19-n9-touchscreen.md`, executed inline. Patch 0034 (LOCAL -> 0035);
`CONFIG_TOUCHSCREEN_ATMEL_MXT=m` pinned in `n9.config`; session script `scripts/touch-test.sh`
(installs `build/modules` over SSH, dumps the chip's objects read-only via the driver's `object`
attribute, markers on fb0, IRQ count per tap; `--summary DIR` redoes the summary). Findings:
- the factory T9 orientation reports X along the panel's long side, Y against the panel's X:
  fixed in DT (`touchscreen-swapped-x-y`, `touchscreen-inverted-y`; the core inverts before swapping);
- the GPIO 61 pad is already mode 4 input pull-up (0x011c) from NOLO: no pinctrl; edge-falling IRQ
  fine (idle growth 0);
- mainline's driver writes T7 (run/deep sleep) and a T6 CALIBRATE on every input open/close: RAM
  only, never BACKUPNV, so the "nothing to NVM" rule holds;
- open, not proven: the first square of each session got no touch-down (v29: 2 IRQs, 0 events).
  Likely a finger during the open-time calibration (factory T8 anti-touch recal is off, T8[4..7] = 0);
  check again once a UI keeps the device open.
Hard rule stays: **no `maxtouch.cfg` in the rootfs**, never `update_fw`/`update_cfg`. Later (design
Approach 2): Nokia's `RM-696_Pyrenees_SMD_ES40_V1_6.bin` into the chip's RAM only, at probe and
reset, when a UI needs edge swipes; it may change T9 ORIENT, so recheck the DT axis properties then.
