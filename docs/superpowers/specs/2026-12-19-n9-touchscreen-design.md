# N9 touchscreen: design (short)

Date: 2026-12-19. Approved by the owner in conversation ("#1 first, record #2 for later").

## Intent

A working touchscreen on our mainline kernel under plain Debian 13, ready for a UI later. There is
no UI yet, so "working" means correct touch events reach Linux, checked over SSH.

## Goals

- The Atmel maXTouch (`atmel_mxt_ts`, already `=m` in omap2plus) probes on the N9 and reports
  touches as an input device.
- Proven on hardware: four corners and a few swipes logged with `evtest`; the reported range and
  axes compared against the 480x854 panel.

## Non-goals

- Nokia's touch settings (edge accuracy), a touch report limit, double-tap-to-wake, protocol A.
- Rotation to match the landscape console (that is only `fbcon=rotate:1`).
- Any UI.

## Anti-goals

- **No write to the touch chip's flash (NVM).** Mainline's driver saves a `maxtouch.cfg` to NVM
  (T6 BACKUPNV) when its CRC differs from the chip's; so no `maxtouch.cfg` may exist in the rootfs's
  `/lib/firmware`. Never use the driver's `update_fw` / `update_cfg` sysfs.

## Constraints

- Safety rules as in `docs/HANDOFF.md` (RAM boot only, nothing written to the phone).
- Upstream-first: the DT change is written as an upstream patch (not sent; upstreaming deferred).
- OLED burn-in: short session, the console blanks after 60 s.

## Approaches

1. **Factory settings only (picked).** One DT patch; the chip runs the settings in its NVM.
   Nothing written, upstream-friendly. Cost: per the reference port, touch-downs near an edge
   report ~15-16 px inside the screen, so edge swipes are unreliable.
2. **Nokia's settings into RAM only (recorded for later).** A driver patch that loads the N9 file
   (`RM-696_Pyrenees_SMD_ES40_V1_6.bin`, harvested; format: 10-byte header, then per object
   `[type][size-1][data]`) at probe and after each reset, without BACKUPNV, as Harmattan's
   `mxt_configure.sh` and the reference port's `atmel-mxt-n9-config.patch` do. Edges right; upstream
   acceptance uncertain. Revisit when a UI needs edge swipes.
3. **Mainline's normal path.** Convert the file to `maxtouch.cfg` (OBP_RAW); the driver saves it
   to NVM once. Edges right, no driver patch, but a permanent write to the touch chip. Not chosen.

## The design

- DT, in `omap3-n9.dts` under `&i2c2`: `touchscreen@4b`, `compatible = "atmel,maxtouch"`,
  `interrupts-extended = <&gpio2 29 IRQ_TYPE_EDGE_FALLING>` (GPIO 61),
  `reset-gpios = <&gpio3 17 GPIO_ACTIVE_LOW>` (GPIO 81), `vdda-supply = <&vaux1>` (2.8 V),
  `vdd-supply = <&vio>` (1.8 V). Source: the reference port's node and stock's
  `board-rm696-peripherals.c`.
- Axes left in the panel's native portrait orientation (no `touchscreen-*` swap/invert unless the
  hardware check shows the chip's own orientation disagrees with the panel's).
- Kernel v28 (new patch before the LOCAL one), `evtest` added to the rootfs package list.

## Left to the builder

- Whether the GPIO 61 pad needs a pinctrl entry (NOLO may already mux it; the reference port sets
  `PIN_INPUT_PULLUP | MUX_MODE4` with off-mode wakeup, which can wait for the suspend phase).
- Whether IRQ edge-falling or level-low behaves better on hardware (mainline's binding examples use
  level-low).
- The hardware session's exact steps.
