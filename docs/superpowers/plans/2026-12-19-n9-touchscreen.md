# N9 Touchscreen (factory settings) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The N9's Atmel maXTouch reports correct touches under Debian on our mainline kernel, running the chip's own factory settings, with nothing written to the chip.

**Architecture:** One upstream-style DT patch adds `touchscreen@4b` to `omap3-n9.dts`; mainline's `atmel_mxt_ts` (already `=m` in omap2plus) binds to it. A host-side session script draws markers at the native panel corners on `/dev/fb0`, the owner taps them, and `evtest` logs what the chip reports.

**Tech Stack:** Linux v7.4-rc7 + `kernel/patches/`, DT, Debian 13 armhf over NFS, `evtest` (already in `/srv/n9-rootfs`), POSIX sh + python3 on the host.

**Spec:** `docs/superpowers/specs/2026-12-19-n9-touchscreen-design.md`

## Global Constraints

- **No write to the touch chip's NVM:** no `maxtouch.cfg` anywhere under `/srv/n9-rootfs/{lib,usr/lib}/firmware`; never touch the driver's `update_fw` / `update_cfg` sysfs.
- Safety rules in `docs/HANDOFF.md` (RAM boot only with a bare `0xFFFF -b`; nothing written to the phone).
- Kernel patches carry **no** Co-authored-by / Co-developed-by / Signed-off-by (owner adds Signed-off-by later); author is the repo's git user. Upstreaming is deferred: nothing is sent.
- The LOCAL OneNAND patch stays last (renumbered 0034 -> 0035).
- Hardware sessions short (OLED burn-in); keep `wait-nolo` armed as the crash catcher; power off at the end.
- Mainline I2C numbering is 0-based: the DT's `i2c2` is `i2c-1`, so the device is `1-004b`.

## Review Focus

1. **Axes vs the panel**: the chip's T9 orientation may not match the panel's native scan (480x854 portrait); a touch on a marker must land within ~20 px of it on both axes. Covered by Task 2's marker check; a mismatch is fixed with `touchscreen-swapped-x-y` / `touchscreen-inverted-x|y` in Task 3, not in userspace.
2. **Reported range**: `ABS_MT_POSITION_X` max 479 and `Y` max 853 (or swapped). The driver reads the range from T9; a factory range of 1023/4095 would need `touchscreen-size-x/y`. Task 2 logs `evtest`'s ranges.
3. **NVM write by accident**: a `maxtouch.cfg` slipped into the rootfs by the firmware harvest. Task 2's script refuses to run if one exists.
4. **IRQ storm or missed IRQ** with `IRQ_TYPE_EDGE_FALLING` (the reference port's, hardware-tested): `/proc/interrupts` count before/after an idle 10 s and after the taps. Idle growth > 0 means a storm; taps with no events means missed edges (then try `IRQ_TYPE_LEVEL_LOW`).
5. **The touch pad's mux** (GPIO 61, pad 0x20c8): set by NOLO today, no DT pinctrl. Task 2 records it from debugfs pinctrl; if it isn't mode 4 input, the fix is a pinctrl entry in the DT patch.

---

### Task 1: Kernel v28 with the touchscreen node

**Files:**
- Modify: `external/linux/arch/arm/boot/dts/ti/omap/omap3-n9.dts` (new commit on branch `n9`, before the LOCAL commit)
- Modify: `kernel/n9.config` (pin `CONFIG_TOUCHSCREEN_ATMEL_MXT=m` so `check-config.sh` verifies it)
- Create: `kernel/patches/0034-ARM-dts-ti-omap3-n9-Add-the-touchscreen.patch`; rename LOCAL to `0035-LOCAL-...`

**Interfaces:**
- Produces: `build/zImage-n9-v28`, `build/zImage-n9-v28-rescue`; v28 modules in `/srv/n9-rootfs/usr/lib/modules/7.4.0-rc7-n9+`; input device named "Atmel maXTouch Touchscreen" at i2c `1-004b`.

- [ ] **Step 1: Check the DTB has no node yet (the failing check)**

Run: `dtc -I dtb -O dts build/kernel/arch/arm/boot/dts/ti/omap/omap3-n9.dtb 2>/dev/null | grep -c maxtouch`
Expected: `0`

- [ ] **Step 2: Add the node in the work tree** — `git -C external/linux rebase -i` is not available, so: `git switch -c tmp HEAD~1`, commit the DT change there, `git cherry-pick` the LOCAL commit, then move `n9` to `tmp`. Node under the existing `&i2c2` in `omap3-n9.dts`, sorted by address (between `camera@10` and `fuel-gauge@55`):

```dts
	touchscreen@4b {
		compatible = "atmel,maxtouch";
		reg = <0x4b>;
		interrupts-extended = <&gpio2 29 IRQ_TYPE_EDGE_FALLING>; /* gpio 61 */
		reset-gpios = <&gpio3 17 GPIO_ACTIVE_LOW>; /* gpio 81 */
		vdda-supply = <&vaux1>;
		vdd-supply = <&vio>;
	};
```

Commit subject `ARM: dts: ti: omap3-n9: Add the touchscreen`; body: Atmel maXTouch on I2C2 at 0x4b, IRQ GPIO 61, reset GPIO 81, supplies vaux1 (2.8 V) / vio (1.8 V), as Nokia's board file `board-rm696-peripherals.c`; the chip runs the configuration in its NVM; credit zsavajji's rm696 port for the node. No tags.

- [ ] **Step 3: Add `CONFIG_TOUCHSCREEN_ATMEL_MXT=m` to `kernel/n9.config`** with a one-line comment (`# Touchscreen (atmel,maxtouch @ i2c2 0x4b); omap2plus has it, pinned here`).

- [ ] **Step 4: Build and check**

Run: `scripts/dev.sh scripts/build-kernel.sh && scripts/check-config.sh`
Expected: both exit 0.
Run: `dtc -I dtb -O dts build/kernel/arch/arm/boot/dts/ti/omap/omap3-n9.dtb 2>/dev/null | grep -A3 'touchscreen@4b'`
Expected: the node with `compatible = "atmel,maxtouch"`.
Run (in the container): `PATH=/opt/dtschema/bin:$PATH make ... W=1 CHECK_DTBS=y ti/omap/omap3-n9.dtb` and diff its warnings against a run on `HEAD~2` (before the new commit).
Expected: no warning mentions `touchscreen@4b`.
Run: `external/linux/scripts/checkpatch.pl kernel/patches/0034-*.patch`
Expected: only the missing Signed-off-by.

- [ ] **Step 5: Export, install, name the images**

`git -C external/linux format-patch --no-signature -o ../../kernel/patches $(cat kernel/BASE)` after removing the old 0034 LOCAL file; `cp build/zImage-n9 build/zImage-n9-v28` and the rescue image likewise (as earlier versions); install `build/modules` into `/srv/n9-rootfs/usr/lib/modules` (HANDOFF "Hardware workflow"). Verify `find /srv/n9-rootfs/usr/lib/modules/7.4.0-rc7-n9+ -name 'atmel_mxt_ts.ko*'` prints one file.

- [ ] **Step 6: Commit** `kernel/patches/`, `kernel/n9.config`: `Touchscreen: DT node (kernel v28, not booted)`.

### Task 2: Touch session script

**Files:**
- Create: `scripts/touch-test.sh`

**Interfaces:**
- Consumes: Task 1's device (`1-004b`, input name "Atmel maXTouch Touchscreen").
- Produces: `build/hw/touch-<time>/` with `dmesg.txt`, `evtest-info.txt`, `pins.txt`, `irq.txt`, one `corner-<name>.log` per corner, `notes.txt` (owner's answers), `summary.txt` (first `ABS_MT_POSITION_X/Y` of each touch vs the marker's centre).

Shape it on `scripts/display-test.sh` (`log`, `ask`, `ph` helpers, `--keep`, trap that blanks and powers off), but for **Debian**: `known_hosts_debian` / `HostKeyAlias=n9-debian`, and power off with `systemctl poweroff`.

- [ ] **Step 1: Write the script**, in this order:
  1. refuse if `/srv/n9-rootfs/{lib,usr/lib}/firmware/maxtouch.cfg` exists, or `uname -r` on the phone differs from the modules installed;
  2. save `dmesg | grep -i -e mxt -e maxtouch -e 1-004b`, `ls /sys/bus/i2c/devices/1-004b/driver`, `evtest --info` style data (`evtest` lists devices: pick the one named "Atmel maXTouch Touchscreen"; `evtest /dev/input/eventN </dev/null` with `timeout 1` prints its ranges), the GPIO 61 pad from `/sys/kernel/debug/pinctrl/*/pins` (pin at offset 0xc8 of the core pad block) and the `atmel_mxt_ts` line of `/proc/interrupts`; 10 s idle, then `/proc/interrupts` again;
  3. read fb0 geometry (`virtual_size`, `stride`, `bits_per_pixel`), stop the cursor blink (`/sys/class/graphics/fbcon/cursor_blink` 0), unblank;
  4. for each corner in `top-left top-right bottom-left bottom-right` of the **native** 480x854 frame (phone held portrait, as the script tells the owner which physical corner that is: native (0,0) is the corner the markers prove), and the centre: clear fb0 to black, draw a 40x40 white square centred 40 px in from that corner (python3 on the host, as `display-test.sh` does), start `timeout 8 evtest /dev/input/eventN` on the phone into `corner-<name>.log`, `ask` the owner to tap the square once;
  5. one swipe each way along the native long axis, logged the same way;
  6. `/proc/interrupts` again, then blank and `systemctl poweroff` unless `--keep`;
  7. write `summary.txt`: for each corner log, the first X/Y after `BTN_TOUCH 1` and the marker centre, with the difference.

- [ ] **Step 2: Syntax check**

Run: `sh -n scripts/touch-test.sh && shellcheck scripts/touch-test.sh`
Expected: no errors (shellcheck warnings fixed or justified inline).

- [ ] **Step 3: Check the marker and summary code off the phone**: run the python marker generator for `480 854 1920 32` and the top-left corner, and check the raw file is 1920*854 bytes with white pixels only in rows/columns 20..59. Feed `summary` a hand-written evtest log with one touch at X 41 Y 39 and check it prints a difference of (1, -1) for top-left.

- [ ] **Step 4: Commit** `scripts/touch-test.sh`: `Touchscreen: session script (marker taps with evtest)`.

### Task 3: Hardware session on v28

**Files:**
- Modify (only if the session needs it): the DT commit from Task 1 (axes, IRQ type, pinctrl) -> v29
- Results: `build/hw/touch-<time>/` (not committed)

- [ ] **Step 1: Boot.** Check no waiter is left (`pgrep -af wait-nolo`), then `build/reference/wait-nolo.sh build/zImage-n9-v28` in the background; the owner power-cycles / replugs; wait for SSH to `n9-debian` (~55 s). Leave the waiter running again afterwards as the crash catcher.

- [ ] **Step 2: Run** `scripts/touch-test.sh` with the owner tapping.
Expected: the driver bound to `1-004b`; ranges 0..479 / 0..853 (either axis order); idle IRQ growth 0; each corner's difference within 20 px on both axes; swipes produce continuous `ABS_MT_POSITION_*` streams; phone powered off at the end.

- [ ] **Step 3: If an axis is swapped or inverted**, or the range is not the panel's, add the matching `touchscreen-swapped-x-y` / `touchscreen-inverted-x` / `touchscreen-inverted-y` / `touchscreen-size-x/y` to the node (amend the Task 1 commit, re-export, build v29) and rerun Steps 1-2. Same for IRQ type (`IRQ_TYPE_LEVEL_LOW`) or a pinctrl entry, per Review Focus 4-5. Expected after the fix: Step 2's expectations hold.

- [ ] **Step 4: Add `Tested on` to the DT commit message** (the kernel image and what passed), re-export the patch, commit.

### Task 4: Hand-off

**Files:**
- Modify: `docs/HANDOFF.md`

- [ ] **Step 1: Update HANDOFF**: "Last updated" line, the "Works on hardware" row (touchscreen, factory settings), the patch stack paragraph (0034 touchscreen, LOCAL 0035), "Not yet" (remove touchscreen; add edge accuracy), the Phone log, and in Later phases replace the touchscreen line with: done with factory settings; **later: Nokia's ES40 settings into RAM only (design Approach 2), when a UI needs edge swipes**.

- [ ] **Step 2: Commit** `docs/HANDOFF.md`: `HANDOFF: touchscreen works on factory settings (v28)`.
