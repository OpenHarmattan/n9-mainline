# N9 LXQt test desktop: design (short)

Date: 2026-12-29. Direction and approach picked by the owner in conversation; this document awaits their approval.

## Intent

A temporary screen for the N9 while the kernel is finished. The owner's long-term goal is Harmattan
ported to Qt 6, so nothing here is meant to last and no time goes into polish. It also gives a first
look at how Qt 6 runs on this CPU without a GPU.

## Goals

- LXQt on the phone's screen in portrait (480x854), started and stopped by hand.
- Usable by finger: tap = click, an on-screen keyboard, larger panel, icons and text.
- Panel, menu, file manager, terminal and settings open and respond to touch.
- Numbers on record: start time, RAM used, CPU use idle and while scrolling.

## Non-goals

- Calls, SMS, or any phone app; a lock screen; gestures and edge swipes; multi-touch.
- Screen rotation, GPU, starting at boot, running without the PC.
- The Harmattan Qt 6 trial (the next step, with its own design).

## Anti-goals

- No kernel change. If one turns out to be needed, stop and ask.
- Nothing written to the phone's storage; no touch configuration file in the root file system.
- With the desktop stopped, the system behaves as it does today (power and modem tests stay valid).

## Constraints

- Safety rules in `docs/HANDOFF.md`: RAM boot only, eMMC read-only. Root is NFS over USB.
- OLED: the screen turns off after 60 s without touch; dark theme.
- oFono stays off at boot. The desktop does not start it, call or send anything.

## Approaches

1. **LXQt on X11 with Openbox (picked).** Light, all in trixie armhf (LXQt 2.1, Qt 6.8). X turns
   touches into mouse events by itself. Cost: cramped at 480 px wide.
2. **XFCE.** Similar weight, but says nothing about Qt 6.
3. **Plasma Mobile or Phosh.** Real phone interfaces, but both want a GPU, which is not set up.

## The design

- **Packages:** a new `desktop` step in `scripts/build-rootfs.sh` installs, without recommended
  extras: `lxqt-core`, `openbox`, `qterminal`, `pcmanfm-qt`, `onboard`, the X server with its
  libinput driver, a small X tool set, and an icon theme and font. The default build is unchanged.
- **Safety copy first:** the step archives the present NFS root to `build/rootfs/` before its first
  install, so the change can be undone.
- **Screen:** X's `modesetting` driver on omapdrm with acceleration off. The panel only updates when
  told to, so the first check is that X's changes reach the glass.
- **Touch:** libinput, axes as they are now (already matched to the portrait panel).
- **Session:** an ordinary user `n9`; a systemd service `n9-desktop`, disabled at boot, starts X and
  LXQt. `systemctl start n9-desktop` and `systemctl stop n9-desktop` over SSH.
- **Look:** one panel at the bottom, about 56 px, with menu, open windows, keyboard button and clock.
  Windows open maximised. Dark theme, single click to open.

```
+----------------------+
| File manager       x |
|                      |
|  Documents           |
|  Music               |
|  Pictures            |
|                      |
|----------------------|
| [ on-screen keys   ] |
|----------------------|
| Menu | windows |K|12:30
+----------------------+
```

## Checks

1. Desktop appears in portrait, the right way up, with no kernel warnings.
2. Owner: taps land in all four corners; types a command in the terminal; opens a folder and scrolls.
3. The screen turns off after 60 s and a touch brings it back.
4. After stopping: the console returns and no desktop process is left.
5. Numbers recorded in `docs/HANDOFF.md`.

If it is too slow to use, that is a result: record it, and it moves the GPU up the list.

## Left to the builder

Exact package names, text scaling, theme, keyboard layout and size, and `matchbox-keyboard` in place
of `onboard` if that is too heavy.
