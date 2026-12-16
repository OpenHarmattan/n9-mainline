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

The milestone-1 design below was approved on 2026-12-16. The host setup, Phase 1a image build and Phase 0.3 backup are done. MyDocs (eMMC p1) was omitted at the owner's direction.

## Current state

Last session: 2026-12-16. Git repo, branch `main`.

**Milestone 1 is open.** The 6.18 reference kernel reached rescue SSH with the project's
initramfs. The 7.4-rc7 image still has no rescue USB link, and Debian 13 over NFS is pending.
The phone returned to stock Harmattan after testing. See the [next hardware checks](#next-hardware-checks).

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

### Phase 1a status: NOLO loaded the image, rescue networking absent

| Step | Status |
|---|---|
| Kernel tree | **Done.** `external/linux` = mainline **v7.4-rc7** (`kernel/BASE`; 7.4 final not out on 2026-12-16, rebase when it is) + `kernel/patches/` on branch `n9`. `scripts/kernel-prepare.sh` recreates it from scratch. After changing the tree, re-export: `git -C external/linux format-patch --no-signature -o ../../kernel/patches $(cat kernel/BASE)`. |
| DT patches | **Done.** 0001 disables the TWL BCI `&charger` (in the N950/N9 dtsi: both are TWL5031). 0002 marks OneNAND `bootloader` + `config` read-only. 0003 adds ramoops @0x8f000000 to the N9 dts. 0004 **LOCAL** (not upstream): the whole-chip `omap2-onenand` partition read-only too, since it spans NOLO and CAL. `dtbs_check W=1`: no new warnings vs v7.4-rc7 (N9 and N950). checkpatch: clean except for the missing `Signed-off-by` (the user must add it before sending; kernel rule: an AI may not add one) and the casing of the AI-attribution trailer. |
| Config | **Done.** `kernel/n9.config` on `omap2plus_defconfig`. `ARCH_OMAP2PLUS_TYPICAL` is off because it selects HIGHMEM; what else it selects is set by hand. `scripts/check-config.sh` fails the build if any fragment line is lost. MUSB is gadget-only (`CONFIG_USB_MUSB_GADGET=y`) since 2026-12-16, matching the working reference; dual-role was in use for all three failed 7.4 boots. |
| Initramfs | **Rescue SSH verified on 6.18.** `initramfs/` (inittab, rcS, etc) + `scripts/build-initramfs.sh`: static busybox and Debian's dropbear + libs (armhf packages in the image), ~4.3 MB. The rcS attempts to feed every `/dev/watchdogN`, sets eMMC read-only when present, sets the heartbeat LED, starts an ECM gadget (`1d6b:0104`, host MAC `02:4e:39:00:00:02`) at `192.168.2.15/24`, then starts key-only dropbear and a telnet fallback on the USB IP. The reference log confirms feeding the OMAP watchdog. The TWL watchdog appeared in sysfs, and feeding it remains unverified. Host key persists in `build/keys/`. |
| Image | **Built.** `scripts/dev.sh scripts/build-kernel.sh` → `build/zImage-n9` (zImage + omap3-n9.dtb, ~7.9 MB, `7.4.0-rc7-n9+`). Verified: appended DTB, charger disabled, partitions read-only, ramoops present, initramfs files owned by root. |
| Host network | `host/n9-usb.nmconnection` now matches the gadget by MAC `02:4E:39:00:00:02` instead of the name `enx024e39000002` (this host named it `enp17s0u4`). It provides NAT (`method=shared`) for Phase 1b. **The installed copy is still the old name-matched one**: reinstall it (command in the file header), then verify it activates on the next rescue boot. The `n9-harmattan-usb` static profile worked for rescue SSH after manual activation. |
| Boot test | **Three 7.4 RAM loads, no rescue USB enumeration.** The first at 20:22 used `scripts/boot.sh`. The screen stayed black, and the owner power-cycled back to Harmattan and verified the stock `2.6.32.54-dfl61-20121301` kernel over USB SSH. The two diagnostic attempts below narrowed the comparison to the kernel and boot path. The exact failure point remains unknown. |

Image build changes to the container: `build-essential` (the kernel needs a host gcc;
`crossbuild-essential-armhf` doesn't pull one in), armhf `busybox-static` + `dropbear-bin`,
and dt-schema in `/opt/dtschema` for `dtbs_check`.

If the first boot shows no USB network, wait about a minute. If the phone then resets, RAM-boot
our kernel again and, if it comes up, read `/sys/fs/pstore` (Harmattan's 2.6.32 can't read
ramoops). A reset loop with nothing on USB points at the watchdogs; the fallback is the NOLO R&D
flags (ask the user first).

For the first attempt, USB showed no spontaneous re-enumeration before the owner's power cycle.
At 20:35 a read-only reference build from `external/linux_mainline_rm696` at
`a036c7b31b72` booted via NOLO and reached rescue SSH with the same initramfs as
the 7.4 build. The host received USB `1d6b:0104` 31 seconds after NOLO disconnected.
Linux named the host interface `enp17s0u4` even though its MAC was `02:4e:39:00:00:02`.
The existing `n9-harmattan-usb` static profile brought up `192.168.2.14/24` on
that interface. Local artifacts in ignored `build/reference/` include `zImage-n9-reference`,
`build.sh` (run in the existing Debian Docker image with the project at `/work`),
`wait-nolo.sh` (watches USB path `8-4` and uses `0xFFFF -l -b`),
`reference-boot.log`, and `pstore-after-mainline.log`.

At 20:37, a warm reboot from reference Linux re-entered NOLO over USB.
NOLO loaded the unchanged 7.4 image with `initcall_debug`, an explicit RAM root and rescue
init, and `omap_wdt.early_enable=1`. No rescue USB device or automatic reset appeared within
the next minute. At 20:39 another RAM boot used the same image and arguments plus
`initcall_blacklist=__omap2_common_pm_late_init` to test the OMAP late power-management path.
In 7.4 that path spins indefinitely with interrupts disabled if the HS ROM's secure RAM save
returns a nonzero status. The reference port documents positive return values on the N9.
The blacklist trial also produced no rescue USB device during the first minute.
The 6.18 reference image booted again after a manual power cycle, with an empty pstore.
That recovery cycle does not establish whether the 7.4 kernel reached ramoops, since
retention across a manual power cycle has not been verified.
After collecting logs, a reboot from the reference shell returned the phone to stock
Harmattan at 20:42. The host saw the stock USB identity `0421:0518`.

### Next hardware checks

Images ready in `build/` (ignored; rebuild with the commands given):

| Image | What | Rebuild |
|---|---|---|
| `build/reference/zImage-n9-reference` | 6.18 reference, known good, `CMDLINE_FORCE` | `scripts/dev.sh build/reference/build.sh` |
| `build/zImage-n9-gadget` | 7.4-rc7, our config with gadget-only MUSB, our DT; `7.4.0-rc7-n9+` | `scripts/dev.sh scripts/build-kernel.sh` |
| `build/zImage-n9-refcfg` | 7.4-rc7 with the reference's `.config` carried over by `olddefconfig` (`CMDLINE_FORCE`, OMAP3 only, no MTD/MMC block), our DT; `7.4.0-rc7-n9-refcfg` | `scripts/dev.sh build/refcfg/build.sh` |
| `build/zImage-n9-dualrole-old` | the image from the three failed boots, kept for comparison | — |

All four have the same initramfs. The two new ones were checked for an appended DTB identical to
the built one, 3 read-only OneNAND partitions, ramoops @0x8f000000, and the TWL BCI disabled.

Our config vs. the reference, beyond MUSB: ours takes NOLO's ATAG cmdline (normally
`init=/sbin/preinit root=/dev/mmcblk0p2 mtdparts=... console=tty0 ...`; what NOLO passes with
`0xFFFF -b` is unverified), the reference forces its own. Ours is also multi-platform
(ARMv6/ARM1176, OMAP4/5, AM33xx, PCI, SATA), has MTD + MMC block built in, `STRICT_KERNEL_RWX`,
`VMAP_STACK`, `STACKPROTECTOR`, `HARDEN_BRANCH_PREDICTOR`, and lacks the reference's
`OMAP3_L2_AUX_SECURE_SAVE_RESTORE`.

Procedure:

1. Validate ramoops retention. Boot the reference, write a unique marker to `/dev/kmsg`, arm
   `boot.sh` with the reference again, warm-reboot with USB connected, and look for the marker in
   `/sys/fs/pstore/console-ramoops-0`.
2. From the reference shell, arm `zImage-n9-gadget` and warm-reboot into it. Check USB
   enumeration (`1d6b:0104`) before diagnosing SSH or IP. If nothing appears in about 2 min, arm
   the reference, and wait for a watchdog/panic reset (keeps RAM) before power-cycling, then read
   pstore.
3. Same with `zImage-n9-refcfg`. If refcfg works and gadget does not, bisect the config
   difference. If neither works, the problem is in 7.4 code or our DT, not the config: next try
   the reference DTB with the 7.4 refcfg kernel.
4. Reinstall the MAC-matched `n9-usb` profile and verify it on the first rescue boot that
   enumerates.

### Host

Arch Linux, kernel 7.3.8, 32 cores, 62 GB RAM, ~350 GB free on /home.

### Phone

- Last seen in Harmattan's regular USB mode (`0421:0518`). In SDK mode (`0421:0519`), to bring
  up the host address after reconnecting, run
  `nmcli connection up n9-harmattan-usb ifname enp17s0u4`, if the temporary profile still exists.
  The phone is at `192.168.2.15`, with SSH login `user`.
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
