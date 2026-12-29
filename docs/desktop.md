# User interface and test desktop

Moved from `docs/HANDOFF.md` on 2026-12-29, wording unchanged.

**Phone UI (direction decided by the owner, 2026-12-29).** The long-term goal is Harmattan recompiled for Qt 6 and new Qt Quick, keeping its look and elements, with closed parts reverse-engineered or rewritten. That is a separate, huge task, so no custom UI is built before it. Order:
1. *Done:* a temporary LXQt desktop, below.
2. *Not a task here since 2026-12-29: a friend of the owner is doing the recompilation, and this project focuses on the kernel.* **A small trial.** Port a Harmattan button, a list and a page transition to Qt 6 and measure them on the phone, to learn how much the port depends on the GPU. No design yet: start with superpowers:brainstorming.
3. Kernel: OFF mode (stock idles at 3 mA, we at 16-19), cameras, then NFC, GPS, FM, TV-out, Bluetooth call audio. The GPU moves up if the trial is too slow.
4. The full port, starting with the QML components and the theme.

- **Harmattan sources:** https://wunderwungiel.pl/MeeGo/cdrom.iso (2.9 GB, July 2012, kernel `2.6.32-20121301` = PR1.3; the owner's mirror). Has `libmeegotouch` 0.25.10, `meegotouchhome` 1.3.2, `mcompositor` 1.1.35, `meegotouchtheme` 0.25.2, `meego-keyboard` 0.8.1, `qt-components` 1.3, `qt4-x11` 4.7.4, `qtwebkit` 2.2. From the package names: no Phone, Messages, Contacts, Browser, Camera or Gallery. `gles-libs` is the SDK emulator's wrapper, not the GPU driver. Older ISOs: `/mnt/storage/N9/source/`.
- **No GPU:** Qt Quick can draw with the CPU ("software adaptation"), without shader effects.

**LXQt test desktop (2026-12-29).** [Design](superpowers/specs/2026-12-29-n9-lxqt-design.md), [plan](superpowers/plans/2026-12-29-n9-lxqt.md). LXQt 2.1, Qt 6.8, Openbox, Onboard, X on omapdrm drawn by the CPU. No kernel change.
- **Use:** `systemctl start n9-desktop` / `stop` over SSH. Install: `scripts/build-rootfs.sh desktop` (not part of `all`; not while the phone runs from the NFS root). Checks: `scripts/desktop-test.sh offline|run|stop|scroll`. Settings: `rootfs/desktop/`; what LXQt saves itself is in `~n9/.config`.
- **Scrolling:** drag the scroll bar. A drag inside a list selects; there is no finger scrolling.
- **Numbers:** starts in 20 s (54 s the first time after boot, over NFS), about 75 MB of memory, CPU 1-4 % idle, 34 % dragging the file list's scroll bar (Xorg 9 %), 96 % drag-selecting in it (Xorg 15 %).
- **Found on the way:** logind moves the desktop's programs out of the service into a login session, and `loginctl terminate-session` does nothing once that is closing, so `n9-desktop-ended` kills the session's scope. Qt needs `qt6-svg-plugins` for the menu icon.
- **Known limits:** the touch that wakes the screen may also click; the clock shows UTC; a desktop that never starts shows as inactive, not failed (reason in `journalctl -u n9-desktop`).
- **Undo:** with the phone off, empty `/srv/n9-rootfs` and unpack `build/rootfs/nfsroot-before-desktop.tar.zst` into it as root (`tar --numeric-owner -xp`). This takes the root back to 2026-12-29 13:56: everything installed or saved on the phone since then is lost, so run `scripts/build-rootfs.sh modules` afterwards. It holds the phone's SSH host keys: do not share it.
