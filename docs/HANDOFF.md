# n9-refresh: handoff

Last updated: 2026-12-16. Read this first, then `docs/research/2026-12-16-n9-mainline-debian-research.md`
for the full findings, hardware table, risks and sources.

## Goal

Nokia N9 (RM-696, TI OMAP3630 HS, 1 GB RAM, stock MeeGo Harmattan PR1.3 on 2.6.32):

1. An **upstream-first mainline Linux kernel**. Updating to a new release should mean rebasing a
   small patch stack, and ideally nothing once the work is upstream.
2. A **fully working plain Debian 13 "trixie" armhf** system on it: Debian toolchain, stock trixie
   repos, apt upgrades.

**Milestone 1:** a bare system boots on the new kernel.

## Decisions so far

| Date | Decision | By |
|---|---|---|
| 2026-12-16 | Plain Debian 13 first. Harmattan/MeeGo UI and packages come "WAAAY later". | user |
| 2026-12-16 | armhf, not armel. Trixie is armel's last release, the Cortex-A8 has VFPv3/NEON, and no Nokia armel blobs are needed. | follows from the above |
| 2026-12-16 | **Milestone-1 design approved** (all four proposed rows below). | user |
| approved | Latest mainline (7.4 is due within days; stable is 7.3.9; 6.18 LTS stays as a fallback). Config = `omap2plus_defconfig` + a small `n9.config` fragment. | Claude, user approved 2026-12-16 |
| approved | omapdrm + DRM panel-dsi-cm for the display, not omapfb. Mainline drivers only. Every patch written to go upstream. | Claude, user approved 2026-12-16 |
| approved | Build in a Debian 13 Docker container on the host. Rootfs via `mmdebstrap --arch=armhf`. | Claude, user approved 2026-12-16 |
| 2026-12-16 | Kernel base **v7.4-rc7** (7.4 final not released yet); rebase onto v7.4 when it ships. | Claude, following the approved "latest mainline" |
| 2026-12-16 | `ARCH_OMAP2PLUS_TYPICAL` off (it selects HIGHMEM); ECM only in the initramfs (RNDIS built, unused); whole-chip OneNAND partition read-only via a LOCAL DT patch. | Claude, Phase 1a |
| approved | Early Debian root over NFS via USB networking, so nothing is written to the phone. The eMMC location is decided later. | Claude, user approved 2026-12-16 |

The milestone-1 design below was approved on 2026-12-16. Phase 0 host side and Phase 1a host side are done; both wait for the phone.

## Current state

Last session: 2026-12-16. Git repo, branch `main`.

### Phase 0 status: host side done, phone side not started

| Step | Status |
|---|---|
| 0.1 Host build env | **Done.** `docker/Dockerfile` → image `n9-build` (Debian trixie: arm-linux-gnueabihf-gcc 14.2, dtc 1.7.2, mmdebstrap 1.5.7, qemu-user-static). `scripts/dev.sh [cmd]` runs in it with the project at `/work`. Host ARM binfmt via Arch `qemu-user-static` + `qemu-user-static-binfmt` (flags PF); an armv7 container runs. |
| 0.2 0xFFFF + udev | **Done, untested on hardware.** 0xFFFF v0.10 (git 9c60802) built natively at `external/0xFFFF/src/0xFFFF` (host libusb-compat). `host/60-nokia-n9.rules` installed; the host also already had `70-nokia-flasher.rules` (0421 + OMAP boot ROM, ModemManager ignore). |
| 0.3 Phone survey, backups, firmware harvest | **Not started: needs the phone.** `scripts/phone-survey.sh` (read-only, saves to `phone-data/`) is written but has never run. Still to write: the backup script (nanddump of all OneNAND partitions, eMMC p2/p3 images, p1 contents, checksums) once the survey shows which tools the phone has. |
| 0.4 Optional baseline RAM boot | **Not started: needs the phone.** |

`.gitignore` keeps `phone-data/`, `backups/`, `firmware/`, `external/` and `build/` out of git.

### Phase 1a status: image built, boot test needs the phone

| Step | Status |
|---|---|
| Kernel tree | **Done.** `external/linux` = mainline **v7.4-rc7** (`kernel/BASE`; 7.4 final not out on 2026-12-16, rebase when it is) + `kernel/patches/` on branch `n9`. `scripts/kernel-prepare.sh` recreates it from scratch. After changing the tree, re-export: `git -C external/linux format-patch --no-signature -o ../../kernel/patches $(cat kernel/BASE)`. |
| DT patches | **Done.** 0001 disables the TWL BCI `&charger` (in the N950/N9 dtsi: both are TWL5031). 0002 marks OneNAND `bootloader` + `config` read-only. 0003 adds ramoops @0x8f000000 to the N9 dts. 0004 **LOCAL** (not upstream): the whole-chip `omap2-onenand` partition read-only too, since it spans NOLO and CAL. `dtbs_check W=1`: no new warnings vs v7.4-rc7 (N9 and N950). checkpatch: clean except for the missing `Signed-off-by` (the user must add it before sending; kernel rule: an AI may not add one) and the casing of the AI-attribution trailer. |
| Config | **Done.** `kernel/n9.config` on `omap2plus_defconfig`. `ARCH_OMAP2PLUS_TYPICAL` is off because it selects HIGHMEM; what else it selects is set by hand. `scripts/check-config.sh` fails the build if any fragment line is lost. |
| Initramfs | **Done.** `initramfs/` (inittab, rcS, etc) + `scripts/build-initramfs.sh`: static busybox and Debian's dropbear + libs (armhf packages in the image), ~4.3 MB. The rcS feeds every `/dev/watchdogN`, makes eMMC read-only, sets the heartbeat LED, starts an ECM gadget (1d6b:0104, fixed MACs, so the host iface is `enx024e39000002`) at 192.168.2.15/24, then dropbear (key only, `build/authorized_keys` = host `~/.ssh/*.pub`) and a telnetd fallback on the USB IP. Host key persists in `build/keys/`. RNDIS is built in the kernel but not used: the host is Linux. |
| Image | **Built.** `scripts/dev.sh scripts/build-kernel.sh` → `build/zImage-n9` (zImage + omap3-n9.dtb, ~7.9 MB, `7.4.0-rc7-n9+`). Verified: appended DTB, charger disabled, partitions read-only, ramoops present, initramfs files owned by root. |
| Host network | `host/n9-usb.nmconnection` (NetworkManager, 192.168.2.14, `shared` = NAT for Phase 1b). **Not installed yet: needs sudo** (command in the file). |
| Boot test | **Not started: needs the phone.** `scripts/boot.sh` runs `0xFFFF -m kernel:build/zImage-n9 -l -b "console=tty0 loglevel=7 printk.devkmsg=on panic=10"`. Do Phase 0.3 (survey + backups) first. |

Image build changes to the container: `build-essential` (the kernel needs a host gcc;
`crossbuild-essential-armhf` doesn't pull one in), armhf `busybox-static` + `dropbear-bin`,
and dt-schema in `/opt/dtschema` for `dtbs_check`.

If the first boot shows no USB network, wait about a minute. If the phone then resets, RAM-boot
our kernel again and, if it comes up, read `/sys/fs/pstore` (Harmattan's 2.6.32 can't read
ramoops). A reset loop with nothing on USB points at the watchdogs; the fallback is the NOLO R&D
flags (ask the user first).

### Host

Arch Linux, kernel 7.3.8, 32 cores, 62 GB RAM, ~350 GB free on /home.

### Phone

- **Not connected yet.** The user offered SSH/USB access, a Harmattan Qt SDK with sysroot and a
  Scratchbox VM. Only the phone is needed; the SDK and VM are irrelevant with Harmattan deferred.
- Unknown, to ask or check: PR1.3? Developer mode? Root via `devel-su`? Ever had a community
  kernel or open mode? NOLO version? Battery health?

## Safety rules (non-negotiable)

1. **Never write** the OneNAND `bootloader` (NOLO) or `config` (CAL, per-device calibration)
   partitions.
2. **The stock kernel stays flashed and we only RAM-boot** (`0xFFFF ... -l -b`) until charging
   works on our kernel. The battery is not removable, so charge in Harmattan.
3. **Full backups before anything else:** all OneNAND partitions (nanddump), eMMC p2/p3 images,
   p1 contents. Keep the stock FIASCO
   `DFL61_HARMATTAN_40.2012.21-3.480.04.1_PR_LEGACY_480_ARM_RM-696_PRD_signed.bin` for a
   full restore.
4. **Disable the `ti,twl4030-bci` charger node** in our DT from the first build. Upstream enables
   it through `twl4030.dtsi`, but the N9's TWL5031 has a different charger block (BCC). The
   reference port disables it too.
5. Keep eMMC read-only from test kernels until Debian-on-eMMC is deliberately started.
   Enforced by the initramfs rcS (`blockdev --setro`); OneNAND is read-only in our DT (patches
   0002 + LOCAL 0004).
6. Nokia firmware is harvested from the user's own phone and never redistributed.

## Milestone-1 design (approved 2026-12-16; deviations noted in the Phase 1a status)

### Phase 0: prep

1. **Host.** A Debian 13 container with `crossbuild-essential-armhf bc bison flex libssl-dev
   libelf-dev device-tree-compiler cpio kmod rsync mmdebstrap qemu-user-static`. Host-side ARM
   binfmt, through the Arch packages `qemu-user-static` + `qemu-user-static-binfmt`, or a
   privileged binfmt container. Ask before installing host packages.
2. **0xFFFF.** Build https://github.com/pali/0xFFFF (needs libusb-compat). Add a udev rule for USB
   vendor `0421` (NOLO shows up as `0421:0105`).
3. **Phone, read-only over SSH under Harmattan.**
   - Record `/proc/cmdline` (NOLO's), `/proc/mtd`, `fdisk -l /dev/mmcblk0`, `dmesg`,
     `/proc/cpuinfo`, the i2c devices in sysfs, `/proc/atags` if present, and the NOLO version.
   - Back up everything (rule 3).
   - Harvest `/lib/firmware/*` (needed: `ti1273*.bin` for BT), the mxt config
     `/usr/share/mxt-config/configs/RM-696_Pyrenees_SMD_ES40_V1_6.bin`, and the CAL dump (for
     the Wi-Fi NVS `wlan-nvs-t1`).
4. **Optional baseline.** RAM-boot the reference port's read-only test image once, to prove the
   0xFFFF flow on this phone. Its pstore at 0x8f000000 can also read our crash logs.

### Phase 1a: mainline kernel + rescue initramfs

- **Kernel:**
  - Built in: `CONFIG_ARM_APPENDED_DTB`, `CONFIG_ARM_ATAG_DTB_COMPAT` (NOLO passes ATAGs, so
    `cat zImage omap3-n9.dtb`), MMC/omap_hsmmc, ext4, devtmpfs, the musb gadget (ECM + RNDIS
    over configfs) with the twl4030-usb PHY, `omap_wdt` + `twl4030_wdt`, pstore/ramoops, and the
    initramfs.
  - Consider the reference port's `VMSPLIT_3G_OPT`, no `HIGHMEM`, `SMP=n`.
- **DT, on top of mainline `omap3-n9.dts`:**
  - ramoops `reserved-memory` (reference: `0x8f000000`, 512 KiB, record 128 KiB, console 256 KiB);
  - `&charger { status = "disabled"; }`.
- **Initramfs:**
  - static busybox + dropbear;
  - the gadget at 192.168.2.15/24, host 192.168.2.14 (Harmattan SDK convention);
  - feeds both watchdogs; `panic=10`.
- **Boot:** a `boot.sh` that waits for NOLO and runs `0xFFFF -m kernel:<image> -l -b "<cmdline>"`.
  Fallback if a watchdog resets the phone: the NOLO R&D flags
  `0xFFFF -R 1` + `-F no-omap-wd,no-ext-wd,no-lifeguard-reset`. Ask the user first; it changes
  the phone's state.
- **Exit:**
  - `ssh root@192.168.2.15` works and `uname -r` shows 7.x;
  - eMMC partitions are visible (read-only);
  - 1 h uptime with no watchdog reset;
  - Harmattan boots normally afterwards;
  - L2 cache confirmed on (HS-part concern).

### Phase 1b: Debian 13 armhf rootfs

- `mmdebstrap --arch=armhf --variant=minbase trixie` + systemd, openssh-server, a USB-gadget
  network unit and a watchdog feeder, served over NFS from the host (`root=/dev/nfs ip=...`).
- **Exit:** reaches multi-user; `apt update` works through host NAT; SSH works; a clean
  journal for N9 basics.

## Later phases (outline)

1. **Phase 2:**
   - display: add `nokia,pyrenees` to `drivers/gpu/drm/panel/panel-dsi-cm.c`, plus DSS/DSI/panel
     DT, omapdrm and fbcon;
   - touchscreen: `atmel,maxtouch` @ i2c2 0x4b, irq `gpio2 29`, reset `gpio3 17`;
   - keys;
   - bq24153 via bq2415x + TWL MADC battery, maybe by adapting rx51_battery;
   - Wi-Fi: wlcore SDIO on mmc3 with linux-firmware wl127x-fw-5 + NVS from CAL (unproven on
     the N9);
   - Bluetooth: hci_nokia;
   - accelerometer and magnetometer; cpufreq/cpuidle;
   - start sending patches upstream.
2. **Phase 3:**
   - audio (twl4030 codec, tlv320dac33, tpa6140a2; sound card in DT);
   - modem (nokia-modem/HSI + oFono);
   - LP5521 LED, vibra;
   - APDS-990x as a new IIO driver (the old one was removed from mainline on 2026-04-27);
   - suspend/off mode (port the reference port's HS-3630 fixes);
   - pick a UI.
3. **Phase 4:**
   - camera;
   - optional SGX (openpvrsgx + TI blobs);
   - the boot decision (Debian-only flashed kernel vs. a kexec loader for dual boot);
   - flash-kernel/postinst writing the OneNAND `kernel` partition;
   - an apt repo for the kernel and device packages;
   - a reproducible image builder.

## Open questions for the user

1. ~~Go-ahead on the milestone-1 design~~ (approved 2026-12-16; latest mainline,
   container build, NFS root first).
2. Phone state (see "Current state"). When can it be plugged into this PC with SSH enabled?
3. Later: keep Harmattan (dual boot), or Debian only? Not needed for milestone 1.
4. Opening the phone to look for UART pads: assumed **no**.

## Unverified items to check as we go

- Whether mainline `wlcore` works on the N9 with a CAL-derived NVS. The reference port used
  Nokia's old wl1271 driver.
- flash-kernel's exact db fields for writing an MTD kernel partition with the DTB appended.
- Whether the `debug::sleep` LED (gpio92) is visible from outside, for a heartbeat.
- The vibra part number, and the FM chip's driver status in mainline.
- Whether NOLO R&D mode has side effects on the N9.
- The L2 cache state after an unsigned RAM boot on this HS part. The reference port has PPA/L2
  fixes.

## Key references

- Reference port (Harmattan-userspace focused, 6.18):
  - docs: https://zsavajji.github.io/rm696_mainline_port/
  - kernel: https://github.com/zsavajji/linux_mainline_rm696 (branch `rm696`; see
    `arch/arm/boot/dts/ti/omap/omap3-n9.dts` and `arch/arm/configs/rm696.config`)
  - build kit: https://github.com/zsavajji/rm696_mainline_port (branch `master`; UNPORTED.md,
    FIRMWARE.md, NOTES.md)
- Mainline DTs: `arch/arm/boot/dts/ti/omap/omap3-n9.dts`, `omap3-n950-n9.dtsi`, `omap3-n950.dts`
- 0xFFFF: https://github.com/pali/0xFFFF (`src/nolo.c` has the R&D flags)
- openpvrsgx (SGX kernel driver): https://github.com/openpvrsgx-devgroup/linux_openpvrsgx
- 2017–2018 N9 patches (pyrenees DT, touch, apds990x): https://github.com/parazyd/arm-sdk/tree/master/extra/patches/linux-n9-patches
