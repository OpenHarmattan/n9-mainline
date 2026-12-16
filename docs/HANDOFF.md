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
| 2026-12-16 | **Boot with a bare `0xFFFF -b`; the kernel forces its built-in cmdline** (`CMDLINE_FORCE`). `0xFFFF -b "<cmdline>"` never reached userspace on NOLO 2.3.6. NOLO's default cmdline (init=, root=, mtdparts=) is ignored, and `MTD_CMDLINE_PARTS` is off so only the read-only DT partitions apply. Phase 1b's NFS root parameters go into `CONFIG_CMDLINE`. | Claude, from hardware results |
| 2026-12-16 | MUSB gadget-only (`USB_MUSB_GADGET`) for now, like the reference. Dual-role was never tested with a bare `-b` boot, so it is not known to be broken; revisit when USB host mode matters. | Claude |

The milestone-1 design below was approved on 2026-12-16. Phase 0 is done, and Phase 1a (the mainline kernel and rescue initramfs) passed its hardware exit checks on 2026-12-16. MyDocs (eMMC p1) was omitted from the backup at the owner's direction.

## Current state

Last session: 2026-12-16 (evening). Git repo, branch `main`.

**Phase 1a is done: mainline 7.4-rc7 runs on the N9.** `build/zImage-n9-v2` RAM-booted through
NOLO, reached the rescue initramfs over USB ECM, and passed the Phase 1a exit checks: SSH as root,
`uname -r` = `7.4.0-rc7-n9+`, eMMC visible and read-only, L2 cache on, both watchdogs fed through
the uptime test (up 1:01, no reset, SSH answered every minute), and stock Harmattan still boots afterwards. Phase 1b (Debian 13 over NFS)
is next. Start with the [next steps](#next-steps).

### Phase 0 status: survey, backups, firmware harvest and reference RAM boot done

| Step | Status |
|---|---|
| 0.1 Host build env | **Done.** `docker/Dockerfile` → image `n9-build` (Debian trixie: arm-linux-gnueabihf-gcc 14.2, dtc 1.7.2, mmdebstrap 1.5.7, qemu-user-static). `scripts/dev.sh [cmd]` runs in it with the project at `/work`. Host ARM binfmt via Arch `qemu-user-static` + `qemu-user-static-binfmt` (flags PF); an armv7 container runs. |
| 0.2 0xFFFF + udev | **Verified on hardware.** 0xFFFF v0.10 (git 9c60802) at `external/0xFFFF/src/0xFFFF` opened NOLO as the logged-in user and sent the RAM image. `host/60-nokia-n9.rules` is installed and sets `ENV{MTP_NO_PROBE}="1"` for 0421. The host already had `70-nokia-flasher.rules`. |
| 0.3 Phone survey, backups, firmware harvest | **Done.** Survey is in `phone-data/survey-20261216-193816/`. Backup is in `backups/n9-20261216-200141/`. All six OneNAND partition dumps, the eMMC MBR and p2/p3 matched their expected sizes and passed the SHA-256 manifest. The owner opted out of p1 (MyDocs). The entire p3 image is zero. p2 was read live, and a disposable copy passed `e2fsck -fn` after journal recovery and metadata repair. The stock firmware archive, including the maXTouch configs, is under `firmware/n9-20261216-200141/` as well. |
| 0.4 Optional baseline RAM boot | **Verified on hardware.** Reference Linux `6.18.55-n9-reference-ga036c7b31b72` reached the project's rescue SSH over ECM. The locally built reference image uses the project's rescue initramfs with eMMC block access, OneNAND, and charging drivers disabled. NOLO loaded it into RAM. Ramoops initialized and pstore contained no retained records. |

`.gitignore` keeps `phone-data/`, `backups/`, `firmware/`, `external/` and `build/` out of git.

The local draft `scripts/backup-phone.sh` was not used for the verified backup. Its remote pipeline can mask a read failure. The completed run used a temporary host-side helper with read-status and exact-size checks.

**Phone / connectivity:**

- The original Wi-Fi survey used **192.168.1.191**. Harmattan developer mode has SSH enabled as `user` (OpenSSH 5.1p1), and `devel-su` works. Credentials are with the owner. Harmattan's SSH needs legacy algorithms: `HostKeyAlgorithms=+ssh-rsa`, `KexAlgorithms=+diffie-hellman-group1-sha1,diffie-hellman-group14-sha1,diffie-hellman-group-exchange-sha1`, `Ciphers=+aes128-cbc,3des-cbc,aes256-cbc`, `MACs=+hmac-sha1`.
- USB SDK mode (`0421:0519`) works after reconnecting the phone. `cdc_ether` provides `enp17s0u4` at USB path `8-4`. The temporary NetworkManager profile `n9-harmattan-usb` sets the host to `192.168.2.14/24`. SSH to `192.168.2.15` checks the same stock host key as Wi-Fi. Earlier, both `cdc_ether` and `rndis_host` unbound immediately and the interfaces ended up under `usbfs`. The first persistent binding coincided with VirtualBox releasing a VM, but the cause of the earlier unbinds was not verified.
- Survey findings (saved in `phone-data/`):
  - NOLO **2.3.6**, firmware **DFL61_HARMATTAN_40.2012.21-3_PR_001**, stock kernel `2.6.32.54-dfl61-20121301` (2012-04-02).
  - SoC **OMAP3630 ES1.2-hs** (IDCODE `2b89102f`); Cortex-A8 rev 2, VFPv3/NEON.
  - OneNAND `mtd0..mtd5` = bootloader 1M, config 2.75M, kernel 16M, log 2M, var 458M, moslo 32M; mtd6 = whole 512M chip (`omap2-onenand`). `mtdparts` in NOLO cmdline matches. `nanddump` 1.30 is at `/usr/sbin/nanddump` (not in default PATH); `md5sum` present, no `sha256sum`; `dd`/`tar`/`gzip` present; no `fdisk`, `/sbin/sfdisk` exists; no `/proc/atags`; no `sudo`.
  - eMMC `/dev/mmcblk0`: p1 9231872 KiB (9 GB, fstab FAT32 `/home/user/MyDocs`, noauto), p2 4194304 KiB (4 GB ext4 root `/`), p3 2097152 KiB (2 GB ext4, fstab `/home`, **not mounted**; `/home` is on rootfs). Surveyed p1 and p3 samples read as all zeros; p1 first 4 MB all zero, `dosfsck` says logical sector size zero — likely blank/unformatted partitions. Verify full-partition hashes before relying on that.
  - `/lib/firmware` has `RM-696_Pyrenees_SMD_ES40_V1_6.bin`, `ti1273*.bin`, `wl1271-fw.bin`, `wl1271-nvs.bin`, `radio-wl1273-fw.bin`, `et8en2-*.bin`, OMAP3 PA blobs; mxt configs also in `/usr/share/mxt-config/configs/`.
  - I2C: TWL5031 @1-48/49/4a/4b; ad58xx @2-0e; smiapp @2-10/37; tlv320dac33 @2-19; as3645a @2-30; lp5521 @2-32 (i2c2, not i2c1); apds990x @2-39; atmel_mxt @2-4b; **tpa6130a2 @2-60** (not tpa6140a2); ak8975 @3-0f; lis3lv02d @3-1d; wl1273-fm @3-22; pn544 @3-2b; bcm4751-gps @3-1fa. Wi-Fi is wl1271 on `mmc1` (SDIO), not mmc3 as previously guessed from the DT outline.
  - Battery power_supply only exposes `usb` (500 mA, present) and `vac` (0, absent); no `bq24153` power_supply node visible.

### Phase 1a status: done on hardware (2026-12-16)

| Step | Status |
|---|---|
| Kernel tree | **Done.** `external/linux` = mainline **v7.4-rc7** (`kernel/BASE`; rebase onto v7.4 when it ships) + `kernel/patches/` on branch `n9`. `scripts/kernel-prepare.sh` recreates it from scratch. After changing the tree, re-export: `rm kernel/patches/*.patch; git -C external/linux format-patch --no-signature -o ../../kernel/patches $(cat kernel/BASE)`. Keep the LOCAL patch last. |
| DT patches | **Done.** 0001 disables the TWL BCI `&charger` (N950/N9 dtsi: both are TWL5031). 0002 marks OneNAND `bootloader` + `config` read-only. 0003 adds ramoops @0x8f000000 to the N9 dts. 0004 adds the secure ROM RNG (`nokia,n900-rom-rng`, same node as the N900) to the N9 dts; without it the kernel has no entropy source and dropbear blocks in `getrandom()`. 0005 **LOCAL** (not upstream): the whole-chip `omap2-onenand` partition read-only too, since it spans NOLO and CAL. `dtbs_check W=1`: no new warnings vs v7.4-rc7 (0004 rechecked on the N9). checkpatch: clean except for the missing `Signed-off-by` (the user must add it before sending; an AI may not) and the casing of the AI-attribution trailer. |
| Config | **Done.** `kernel/n9.config` on `omap2plus_defconfig`. `ARCH_OMAP2PLUS_TYPICAL` off (it selects HIGHMEM), its other selects set by hand. Forced built-in cmdline `console=tty0 loglevel=7 printk.devkmsg=on panic=10`; `MTD_CMDLINE_PARTS` off; MUSB gadget-only; `HW_RANDOM` + `HW_RANDOM_OMAP3_ROM` built in. `scripts/check-config.sh` fails the build if any fragment line is lost. Still a broad multi-platform build (ARMv6, OMAP4/5, AM33xx, PCI, SATA come from omap2plus_defconfig); trimming is optional. |
| Initramfs | **Verified on 7.4.** `initramfs/` + `scripts/build-initramfs.sh`: static busybox, Debian's dropbear + libs, ~4.3 MB. rcS: watchdog feeders on `/dev/watchdog0` (OMAP) and `watchdog1` (TWL), then `mdev -d` + `etc/mdev.conf` run `/sbin/n9-setro` for every `mmcblk*` device as it appears, heartbeat LED, ECM gadget (`1d6b:0104`, host MAC `02:4e:39:00:00:02`) at `192.168.2.15/24`, key-only dropbear, telnet fallback (`telnetd`, no password) on the USB IP. Host key persists in `build/keys/`. |
| Image | **Built and booted.** `scripts/dev.sh scripts/build-kernel.sh` → `build/zImage-n9` (zImage + omap3-n9.dtb, ~7.9 MB). `build/zImage-n9-v2` is the image that passed the checks. `build/zImage-n9-v3` = v2 + the mdev hook in rcS: **built, not yet booted** (the hook itself was tested live on v2). |
| Host network | **Verified.** `host/n9-usb.nmconnection` matches the gadget by MAC `02:4E:39:00:00:02` (this host names it `enp17s0u4`, not `enx…`) and is installed. It activated by itself on every rescue boot and gives the host `192.168.2.14/24` with `method=shared` (NAT, untested so far). |
| Exit checks | SSH + 7.x: ✅. eMMC visible (as **`mmcblk1`** on mainline, p1–p3 + boot0/1 + rpmb) and read-only: ✅ after the fix below. 1 h uptime with no watchdog reset: ✅ (21:13–22:14, `build/hw/06-uptime.log`; both feeders, mdev and dropbear still running, 990 MB free). L2 cache on: ✅ measured with `tools/memlat.c` (L1 ≈5 ns, 64–192 KiB 17–48 ns, DRAM 208–264 ns; with L2 off the middle band would be at DRAM latency). Harmattan boots normally afterwards: ✅ (21:06, stock USB `0421:0518`). Ramoops retention across a warm reboot through NOLO: ✅ (marker found in `console-ramoops-0` under 6.18). |

#### How the 7.4 boot was fixed (2026-12-16)

1. **The boot method, not the kernel.** Every boot started with `0xFFFF -b "<cmdline>"` (the
   old `scripts/boot.sh`) stayed black with no USB: three 7.4 attempts and, at 20:51, the
   known-good 6.18 reference. Every boot started with a bare `-b` (how the 20:35 reference boot
   was done, via `build/reference/wait-nolo.sh`) came up in 30–35 s. Why NOLO behaves this way
   was not investigated. `boot.sh` now sends no cmdline.
2. **SSH hung on 7.4**: dropbear accepted TCP but sent no banner. No hardware RNG → crng not
   seeded. Fixed by DT patch 0004 + the built-in ROM RNG driver: `random: crng init done` at
   3.3 s, `rng_current` = `omap3-rom`.
3. **eMMC came up writable**: on 7.4 the card probes at ~4.2 s, after rcS's one-shot
   `blockdev --setro` loop (the 6.18 reference had MMC block disabled, so it never showed).
   Set read-only by hand at once over SSH, then fixed with the mdev hotplug hook.

Diagnostic images (ignored `build/`, may be deleted): `build/zImage-n9-refcfg` (the 6.18
reference `.config` carried onto 7.4 by `olddefconfig`, built by `build/refcfg/build.sh`; it
booted and gave the first 7.4 shell, over telnet), `build/zImage-n9-gadget` (our old config +
gadget MUSB, never booted), `build/zImage-n9-dualrole-old` (the image of the three failed boots).
Boot logs from the session are in `build/hw/`.

Image build changes to the container: `build-essential` (the kernel needs a host gcc;
`crossbuild-essential-armhf` doesn't pull one in), armhf `busybox-static` + `dropbear-bin`,
and dt-schema in `/opt/dtschema` for `dtbs_check`
(`PATH=/opt/dtschema/bin:$PATH make ... W=1 CHECK_DTBS=y ti/omap/omap3-n9.dtb`).

#### Hardware workflow that works

- **Cold start:** start the waiter, then power the phone off in Harmattan and unplug/replug USB
  (port `8-4` on this host). NOLO shows up as `0421:0105` for about a second.
  - `scripts/boot.sh [image]` (0xFFFF waits on any port), or
  - `NOLO_WAIT=<s> build/reference/wait-nolo.sh [image]` (polls sysfs `8-4`, redacts the serial).
  - `build/hw/chain.sh IMG` boots IMG at the next NOLO and the 6.18 reference at the one after
    (for reading pstore after a crash).
- **From the 6.18 reference**, `reboot` re-enters NOLO's USB mode, so a waiter can load the next
  image without touching the phone. **From 7.4, `reboot` skips NOLO's USB stage and boots
  Harmattan** (seen once, 21:06): every new 7.4 boot needs the owner's power cycle. Not yet
  understood; compare what the reference kernel does at reboot (reboot mode / NOLO flags).
- SSH to the rescue system:
  `ssh -o UserKnownHostsFile=build/reference/known_hosts -o HostKeyAlias=n9-rescue root@192.168.2.15`
  (the known_hosts entry is stored under the alias `n9-rescue`). Telnet fallback:
  `ncat 192.168.2.15 23` (no `nc` on this host).
- A hang shows as no `1d6b:0104` within ~60 s of NOLO. With `panic=10` and the watchdogs, a hang
  after the watchdog driver loads should reset (warm, ramoops kept); a hang before it needs a power
  cycle (ramoops retention across a power cycle unverified).
- Before starting a background waiter, check none is left over (`pgrep -af wait-nolo`): two
  waiters race for NOLO. Kill them by PID, not `pkill -f` with a pattern that matches your own shell.

### Next steps

1. **Cold-boot `build/zImage-n9-v3`** (`scripts/boot.sh build/zImage-n9-v3`, owner power-cycles)
   and check `dmesg | grep n9-init` shows `set mmcblk1… read-only (hotplug)` for every eMMC
   device, and all `/sys/block/mmcblk1*/ro` = 1, without manual help.
2. **Phase 1b**: mmdebstrap the trixie armhf rootfs, NFS export on the host, rcS
   `switch_root` (or a kernel `root=/dev/nfs`, set in `CONFIG_CMDLINE`, since NOLO can't pass
   one), verify NAT through `n9-usb` for `apt update`.
3. Optional: find out why reboot from 7.4 bypasses NOLO's USB mode (convenience: fewer power cycles).
4. Rebase onto v7.4 when it is released.
5. Prepare 0001–0004 for upstream: the owner adds `Signed-off-by`, checks the N950 for
   0001/0002 (and whether it is HS and also wants the ROM RNG).

### Host

Arch Linux, kernel 7.3.8, 32 cores, 62 GB RAM, ~350 GB free on /home.

### Phone

- At the end of the last session: running the 7.4 rescue system (v2) from RAM after the uptime
  test. Rebooting it (`reboot` over SSH) returns it to stock Harmattan. Battery was about 30 %
  before the hardware session: let it charge in Harmattan before long tests (none of our
  kernels charge).
- In Harmattan SDK mode (`0421:0519`), bring up the host address with
  `nmcli connection up n9-harmattan-usb ifname enp17s0u4`, if the temporary profile still exists.
  The phone is at `192.168.2.15`, with SSH login `user`.
- The eMMC is `mmcblk0` under Harmattan's 2.6.32 but `mmcblk1` under mainline (it is on `mmc1`).
- Known from survey: PR1.3 (`DFL61_HARMATTAN_40.2012.21-3_PR_001`), NOLO 2.3.6, OMAP3630
  ES1.2-hs, stock kernel 2012-04-02. Battery health not measured; no evidence of a community
  kernel or open mode, and p1/p3 read as blank/unformatted (worth asking the user whether this
  phone was ever configured/flashed differently).
- USB SDK mode carried the backup. Wi-Fi worked for the survey at about 1 MB/s.
- The user supplied the stock PR1.3 FIASCO
  image from `/mnt/storage/N9/firmwares/`. A copy is in the backup's `restore/` directory and
  its SHA-256 matches the source. `0xFFFF -i` rejects an image type mismatch on this bundle.
  Identification with `-n -i` reports the expected PR1.3 release and RM-696 images, with
  checksum and type checking disabled. Restore capability has not been tested.

## Safety rules (non-negotiable)

1. **Never write** the OneNAND `bootloader` (NOLO) or `config` (CAL, per-device calibration)
   partitions.
2. **The stock kernel stays flashed and we only RAM-boot** (`0xFFFF ... -l -b`) until charging
   works on our kernel. The battery is not removable, so charge in Harmattan.
3. **Backups before any RAM boot:** all OneNAND partitions (nanddump), eMMC p2/p3 images,
   and usually p1 contents. The owner opted out of p1 (MyDocs) for this phone on 2026-12-16.
   Keep the stock FIASCO
   `DFL61_HARMATTAN_40.2012.21-3.480.04.1_PR_LEGACY_480_ARM_RM-696_PRD_signed.bin` for a
   full restore. (`scripts/backup-phone.sh` dumps p1 as a raw image too: `devel-su` on
   Harmattan has uid 0 but no capabilities, so the phone cannot mount p1 read-only to tar it.)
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
   - Wi-Fi: wlcore SDIO on mmc1 (survey shows wl1271 on `mmc1`) with linux-firmware wl127x-fw-5
     + NVS from CAL or the stock `wl1271-nvs.bin` (unproven on the N9);
   - Bluetooth: hci_nokia;
   - accelerometer and magnetometer; cpufreq/cpuidle;
   - start sending patches upstream.
2. **Phase 3:**
   - audio (twl4030 codec, tlv320dac33, tpa6130a2; sound card in DT);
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
2. ~~Phone state / access~~ (answered 2026-12-16: developer mode + SSH on Wi-Fi at
   192.168.1.191; survey done). The stock FIASCO file is in `/mnt/storage/N9/firmwares/`.
3. Later: keep Harmattan (dual boot), or Debian only? Not needed for milestone 1.
4. Opening the phone to look for UART pads: assumed **no**.
5. Was this phone ever flashed/reset/opened before? p1 (MyDocs FAT32) and p3 (fstab `/home`)
   read as blank/unformatted, and `/home` currently lives on p2 rootfs — confirm that is
   expected before relying on the backup story.

## Unverified items to check as we go

- What caused the earlier USB SDK-mode unbinds. The link stayed up after reconnecting the phone.
- Whether p1 is completely empty. The surveyed samples were zero and the owner opted out of a full read. The complete p3 image was verified to be zero.
- Whether mainline `wlcore` works on the N9 with a CAL-derived NVS. The reference port used
  Nokia's old wl1271 driver.
- flash-kernel's exact db fields for writing an MTD kernel partition with the DTB appended.
- Whether the `debug::sleep` LED (gpio92) is visible from outside, for a heartbeat.
- The vibra part number, and the FM chip's driver status in mainline.
- Whether NOLO R&D mode has side effects on the N9.
- ~~The L2 cache state after an unsigned RAM boot~~: on under 7.4 (latency measurement, 2026-12-16).
- Why `0xFFFF -b "<cmdline>"` breaks booting on NOLO 2.3.6, and why a reboot from 7.4 skips NOLO's USB stage.
- Whether ramoops survives a manual power cycle (it does survive a warm reboot).
- Whether dual-role MUSB works with a bare `-b` boot (never tested).
- Host NAT through `n9-usb` (`method=shared`) for the phone.
- 7.4 logs `onenand_wait: controller error = 0x0400` once at OneNAND probe (3.7 s). Probably a read-ECC
  report from the probe's reads, harmless with everything read-only, but check before ever writing OneNAND.
- `ti-sysc 48318000.target-module: probe ... failed with error -16` (GPTIMER1, likely in use as the
  clocksource; also seen with the refcfg build). `mtdoops` is built in but has no device configured.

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
