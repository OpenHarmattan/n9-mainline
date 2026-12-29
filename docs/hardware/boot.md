# Boot, rescue system and Debian over NFS

Moved from `docs/HANDOFF.md` on 2026-12-29, wording unchanged. Phases 0, 1a and 1b.

## Safe reboot, v51 (2026-12-29)

Rescue image `build/zImage-n9-v51-rescue` (`4521c409a9b177dd`), global software reset with the SDRAM in self-refresh.
Log `build/hw/reboot-20261229-160554/`.

- **Reset: 9 of 9 came back in NOLO's USB mode**, sysrq-b after 3 s, 8 orderly reboots after 5-6 s. No Harmattan.
- **Boot hang, cause unknown:** after the 8th orderly reboot NOLO took the image, but the kernel never came up on
  USB, and no watchdog reset the phone in 13 minutes. The owner restarted it with the power key; that boot had no
  pstore records. The test stopped there, so 10 reboots in a row are **not** passed.
- Both watchdog drivers stop their watchdog at probe (OMAP: 1.3 s) and rcS starts them at 4.35 s, so a hang before
  that is never rescued. It is not known whether v50 and older hang like this too: they never had so many boots in a row.
- **Forced panic passes:** sysrq-c, NOLO again and the image loaded 13 s after the command, console log kept in
  pstore. Log `build/hw/panic-20261229-162828/`.
- **The hang did not come back in 22 more boots.** Diagnostic image `build/zImage-n9-v51d-rescue`
  (`cdb126b5a22e12d2`): v51 with `omap_wdt.early_enable=1 watchdog.handle_boot_enabled=0 consoleblank=600`, so the
  OMAP watchdog runs from 1.3 s until rcS feeds it. sysrq-b and 20 of 20 orderly reboots back in NOLO after 3-6 s,
  log `build/hw/hang-20261229-162959/`. In all, 1 hang in 34 boots of v51 and v51d. The cause is still unknown, and
  the changed command line may hide it. `build/hang-hunt.sh` (not in git) repeats the test and saves a hung boot's log.
- **Debian passes:** `build/zImage-n9-v51` (`0d1e0fa299cd5a70`, v50's modules in the NFS root) reached "running" with
  no failed units, both watchdogs fed and the eMMC read-only. One `systemctl reboot` was back in NOLO after 11 s.
  Log `build/hw/debian-reboot-20261229-164639/`.
- **From v52 on the OMAP watchdog stays on during boot** (`omap_wdt.early_enable=1`, no kernel pings before rcS), so
  a hang after 1.3 s should end in a reset with its log in pstore. Not seen working on a real hang yet.

## Summary

**Phase 1b is done: Debian 13 armhf runs on the N9 over NFS (milestone 1 reached).**
`build/zImage-n9-v4` booted at 22:31 with a power cycle, mounted `192.168.2.14:/srv/n9-rootfs` at 6 s,
switched to systemd and reached `running` with no failed units 40 s after the kernel started.
SSH works, `apt update` works through host NAT, NTP synced the clock, and every eMMC device stayed
read-only. Details are in the [Phase 1b status](#phase-1b-status-done-on-hardware-2026-12-16).

Phase 1a, for reference: **mainline 7.4-rc7 runs on the N9.** `build/zImage-n9-v2` RAM-booted through
NOLO, reached the rescue initramfs over USB ECM, and passed the Phase 1a exit checks: SSH as root,
`uname -r` = `7.4.0-rc7-n9+`, eMMC visible and read-only, L2 cache on, both watchdogs fed through
the uptime test (up 1:01, no reset, SSH answered every minute), and stock Harmattan still boots afterwards. Start with the [next steps](../HANDOFF.md#next-steps).

### Phase 0 status: survey, backups, firmware harvest and reference RAM boot done

| Step | Status |
|---|---|
| 0.1 Host build env | **Done.** `docker/Dockerfile` → image `n9-build` (Debian trixie: arm-linux-gnueabihf-gcc 14.2, dtc 1.7.2, mmdebstrap 1.5.7, qemu-user-static). `scripts/dev.sh [cmd]` runs in it with the project at `/work`. Host ARM binfmt via Arch `qemu-user-static` + `qemu-user-static-binfmt` (flags PF); an armv7 container runs. |
| 0.2 0xFFFF + udev | **Verified on hardware.** 0xFFFF v0.10 (git 9c60802) at `external/0xFFFF/src/0xFFFF` opened NOLO as the logged-in user and sent the RAM image. `host/60-nokia-n9.rules` is installed and sets `ENV{MTP_NO_PROBE}="1"` for 0421. The host already had `70-nokia-flasher.rules`. |
| 0.3 Phone survey, backups, firmware harvest | **Done.** Survey is in `phone-data/survey-20261216-193816/`. Backup is in `backups/n9-20261216-200141/`. All six OneNAND partition dumps, the eMMC MBR and p2/p3 matched their expected sizes and passed the SHA-256 manifest. The owner opted out of p1 (MyDocs). The entire p3 image is zero. p2 was read live, and a disposable copy passed `e2fsck -fn` after journal recovery and metadata repair. The stock firmware archive, including the maXTouch configs, is under `firmware/n9-20261216-200141/` as well. |
| 0.4 Optional baseline RAM boot | **Verified on hardware.** Reference Linux `6.18.55-n9-reference-ga036c7b31b72` reached the project's rescue SSH over ECM. The locally built reference image uses the project's rescue initramfs with eMMC block access, OneNAND, and charging drivers disabled. NOLO loaded it into RAM. Ramoops initialized and pstore contained no retained records. |

`.gitignore` keeps `phone-data/`, `backups/`, `firmware/`, `external/` and `build/` out of git.

**2026-12-29:** `scripts/backup-phone.sh` now checks the read status and exact sizes. What follows is about the old version.

The local draft `scripts/backup-phone.sh` was not used for the verified backup. Its remote pipeline can mask a read failure. The completed run used a temporary host-side helper with read-status and exact-size checks.

**Phone / connectivity:**

- The original Wi-Fi survey used **192.168.1.191**. Harmattan developer mode has SSH enabled as `user` (OpenSSH 5.1p1), and `devel-su` works. Credentials are with the owner. Harmattan's SSH needs legacy algorithms: `HostKeyAlgorithms=+ssh-rsa`, `KexAlgorithms=+diffie-hellman-group1-sha1,diffie-hellman-group14-sha1,diffie-hellman-group-exchange-sha1`, `Ciphers=+aes128-cbc,3des-cbc,aes256-cbc`, `MACs=+hmac-sha1`.
- USB SDK mode (`0421:0519`) works after reconnecting the phone. `cdc_ether` provides `enp17s0u4` at USB path `8-4`. The temporary NetworkManager profile `n9-harmattan-usb` sets the host to `192.168.2.14/24`. SSH to `192.168.2.15` checks the same stock host key as Wi-Fi. Earlier, both `cdc_ether` and `rndis_host` unbound immediately and the interfaces ended up under `usbfs`. The first persistent binding coincided with VirtualBox releasing a VM, but the cause of the earlier unbinds was not verified.
- Survey findings (saved in `phone-data/`):
  - NOLO **2.3.6**, firmware **DFL61_HARMATTAN_40.2012.21-3_PR_001**, stock kernel `2.6.32.54-dfl61-20121301` (2012-04-02).
  - SoC **OMAP3630 ES1.2-hs** (IDCODE `2b89102f`); Cortex-A8 rev 2, VFPv3/NEON.
  - OneNAND `mtd0..mtd5` = bootloader 1M, config 2.75M, kernel 16M, log 2M, var 458M, moslo 32M; mtd6 = whole 512M chip (`omap2-onenand`). `mtdparts` in NOLO cmdline matches. `nanddump` 1.30 is at `/usr/sbin/nanddump` (not in default PATH); `md5sum` present, no `sha256sum`; `dd`/`tar`/`gzip` present; no `fdisk`, `/sbin/sfdisk` exists; no `/proc/atags`; no `sudo`.
  - eMMC `/dev/mmcblk0`: p1 9231872 KiB (9 GB, fstab FAT32 `/home/user/MyDocs`, noauto), p2 4194304 KiB (4 GB ext4 root `/`), p3 2097152 KiB (2 GB ext4, fstab `/home`, **not mounted**; `/home` is on rootfs). Surveyed p1 and p3 samples read as all zeros; p1 first 4 MB all zero, `dosfsck` says logical sector size zero — likely blank/unformatted partitions. Expected md5 if all zero: p1 `64e6ea7b73eb624bae874d2cb951c565` (9453436928 bytes), p3 `1b4c9fc3da679513a52935fde59dc857` (2147483648 bytes). Verify full-partition hashes before relying on that.
  - `/lib/firmware` has `RM-696_Pyrenees_SMD_ES40_V1_6.bin`, `ti1273*.bin`, `wl1271-fw.bin`, `wl1271-nvs.bin`, `radio-wl1273-fw.bin`, `et8en2-*.bin`, OMAP3 PA blobs; mxt configs also in `/usr/share/mxt-config/configs/`.
  - I2C: TWL5031 @1-48/49/4a/4b; ad58xx @2-0e; smiapp @2-10/37; tlv320dac33 @2-19; as3645a @2-30; lp5521 @2-32 (i2c2, not i2c1); apds990x @2-39; atmel_mxt @2-4b; **tpa6130a2 @2-60** (not tpa6140a2); ak8975 @3-0f; lis3lv02d @3-1d; wl1273-fm @3-22; pn544 @3-2b; bcm4751-gps @3-1fa. Wi-Fi is wl1271 on `mmc1` (SDIO), not mmc3 as previously guessed from the DT outline.
  - Battery power_supply only exposes `usb` (500 mA, present) and `vac` (0, absent); no `bq24153` power_supply node visible.

### Phase 1a status: done on hardware (2026-12-16)

| Step | Status |
|---|---|
| Kernel tree | **Done.** `external/linux` = mainline **v7.4** (`kernel/BASE`) + `kernel/patches/` on branch `n9` (now `n9-v43`; each version has its own branch). `scripts/kernel-prepare.sh` recreates it from scratch. After changing the tree, re-export: `rm kernel/patches/*.patch; git -C external/linux format-patch --no-signature -o ../../kernel/patches $(cat kernel/BASE)`. Keep the LOCAL patch last (OneNAND, 0070 as of v42; the DSI debug switch was dropped for v12). |
| DT patches | **Done.** 0001 disables the TWL BCI `&charger` (N950/N9 dtsi: both are TWL5031). 0002 marks OneNAND `bootloader` + `config` read-only. 0003 adds ramoops @0x8f000000 to the N9 dts. 0004 adds the secure ROM RNG (`nokia,n900-rom-rng`, same node as the N900) to the N9 dts; without it the kernel has no entropy source and dropbear blocks in `getrandom()`. **LOCAL** (not upstream, last in the stack: 0070 as of v42): the whole-chip `omap2-onenand` partition read-only too, since it spans NOLO and CAL. `dtbs_check W=1`: no new warnings vs v7.4-rc7 (0004 rechecked on the N9). checkpatch: clean except for the missing `Signed-off-by` (the user must add it before sending; an AI may not) and the casing of the AI-attribution trailer. |
| Config | **Done.** `kernel/n9.config` on `omap2plus_defconfig`. `ARCH_OMAP2PLUS_TYPICAL` off (it selects HIGHMEM), its other selects set by hand. Forced built-in cmdline `console=tty0 loglevel=7 printk.devkmsg=on panic=10`; `MTD_CMDLINE_PARTS` off; MUSB gadget-only; `HW_RANDOM` + `HW_RANDOM_OMAP3_ROM` built in. `scripts/check-config.sh` fails the build if any fragment line is lost. Still a broad multi-platform build (ARMv6, OMAP4/5, AM33xx, PCI, SATA come from omap2plus_defconfig); trimming is optional. |
| Initramfs | **Verified on 7.4.** `initramfs/` + `scripts/build-initramfs.sh`: static busybox, Debian's dropbear + libs, ~4.3 MB. rcS: watchdog feeders on `/dev/watchdog0` (OMAP) and `watchdog1` (TWL), then `mdev -d` + `etc/mdev.conf` run `/sbin/n9-setro` for every `mmcblk*` device as it appears, heartbeat LED, ECM gadget (`1d6b:0104`, host MAC `02:4e:39:00:00:02`) at `192.168.2.15/24`, key-only dropbear, telnet fallback (`telnetd`, no password) on the USB IP. Host key persists in `build/keys/`. |
| Image | **Built and booted.** `scripts/dev.sh scripts/build-kernel.sh` → `build/zImage-n9` (zImage + omap3-n9.dtb, ~7.9 MB). `build/zImage-n9-v2` is the image that passed the checks. `build/zImage-n9-v3` = v2 + the mdev hook in rcS: **built, not yet booted** (the hook itself was tested live on v2). |
| Host network | **Verified.** `host/n9-usb.nmconnection` matches the gadget by MAC `02:4E:39:00:00:02` (this host names it `enp17s0u4`, not `enx…`) and is installed. It activated by itself on every rescue boot and gives the host `192.168.2.14/24` with `method=shared` (NAT, untested so far). |
| Exit checks | SSH + 7.x: ✅. eMMC visible (as **`mmcblk1`** on mainline, p1–p3 + boot0/1 + rpmb) and read-only: ✅ after the fix below. 1 h uptime with no watchdog reset: ✅ (21:13–22:14, `build/hw/06-uptime.log`; both feeders, mdev and dropbear still running, 990 MB free). L2 cache on: ✅ measured with `tools/memlat.c` (L1 ≈5 ns, 64–192 KiB 17–48 ns, DRAM 208–264 ns; with L2 off the middle band would be at DRAM latency). Harmattan boots normally afterwards: ✅ (21:06, stock USB `0421:0518`). Ramoops retention across a warm reboot through NOLO: ✅ (marker found in `console-ramoops-0` under 6.18). |

#### How the 7.4 boot was fixed (2026-12-16)

1. **The boot method, not the kernel.** Every boot started with `0xFFFF -b "<cmdline>"` (the
   old `scripts/boot.sh`) stayed black with no USB: three 7.4 attempts and, at 20:51, the
   known-good 6.18 reference. Every boot started with a bare `-b` (how the 20:35 reference boot
   was done, via `scripts/wait-nolo.sh`) came up in 30–35 s. Why NOLO behaves this way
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
  - `NOLO_WAIT=<s> scripts/wait-nolo.sh [image]` (polls sysfs `8-4`, redacts the serial).
  - `build/hw/chain.sh IMG` boots IMG at the next NOLO and the 6.18 reference at the one after
    (for reading pstore after a crash).
- **From the 6.18 reference**, `reboot` re-enters NOLO's USB mode, so a waiter can load the next
  image without touching the phone. **From 7.4, `reboot` skips NOLO's USB stage and boots
  Harmattan** (seen once, 21:06): every new 7.4 boot needs the owner's power cycle. Not yet
  understood; compare what the reference kernel does at reboot (reboot mode / NOLO flags).
- **Fastest cycle from Debian:** start the waiter, `ssh … root@192.168.2.15 systemctl poweroff`
  (the phone really powers off and drops off the bus), then the owner unplugs and replugs USB:
  NOLO comes up and the waiter loads the image, with no Harmattan boot in between. Debian on
  NFS needs ~55 s from NOLO to SSH.
- Rebuild loop: `scripts/dev.sh scripts/build-kernel.sh` (kernel + modules + initramfs), then
  `cp build/zImage-n9 build/zImage-n9-vN`. Rootfs changes go in `rootfs/overlay/` and
  `scripts/build-rootfs.sh` (`FORCE=1 scripts/build-rootfs.sh install` wipes `/srv/n9-rootfs`),
  or straight into the live root over SSH as root on the phone (`no_root_squash`). New modules:
  `tar -C build/modules/lib/modules -cf - . | ssh … 'tar --no-same-owner -C /usr/lib/modules -xf -'`.
- Uptime check loop (one line a minute):
  `for i in $(seq 62); do echo "$(date +%T) $(ssh … 'uptime; systemctl is-system-running' | tr '\n' ' ')" >>build/hw/LOG; sleep 60; done`
- SSH to the rescue system:
  `ssh -o UserKnownHostsFile=build/reference/known_hosts -o HostKeyAlias=n9-rescue root@192.168.2.15`
  (the known_hosts entry is stored under the alias `n9-rescue`). Telnet fallback:
  `ncat 192.168.2.15 23` (no `nc` on this host).
- A hang shows as no `1d6b:0104` within ~60 s of NOLO. With `panic=10` and the watchdogs, a hang
  after the watchdog driver loads should reset (warm, ramoops kept); a hang before it needs a power
  cycle (ramoops retention across a power cycle unverified).
- Before starting a background waiter, check none is left over (`pgrep -af wait-nolo`): two
  waiters race for NOLO. Kill them by PID, not `pkill -f` with a pattern that matches your own shell.

### Phase 1b status: done on hardware (2026-12-16)

| Step | Status |
|---|---|
| Boot flow | **Verified.** `initramfs/init` is PID 1. It runs rcS, reads `n9.nfsroot=` from `/proc/cmdline`, waits for `mmcblk1` and refuses to go on unless every `mmcblk*` `ro` = 1, retries the NFSv4.1 mount for 60 s, then kills the busybox `watchdog` and `mdev` daemons, moves `/dev /proc /sys` and `switch_root`s. Any failure, a missing `/sbin/init`, or a file `/etc/n9-rescue` in the NFS root, means `exec busybox init` (the rescue system, `inittab` without `sysinit`). `build/zImage-n9-v4` passed (it also contains v3's mdev hook, which worked: every device was set read-only by hotplug). |
| Rootfs | **Built and in use.** `scripts/build-rootfs.sh [build\|install\|all]`: mmdebstrap trixie armhf minbase in a privileged root container → `build/rootfs/trixie-armhf.tar` (194 MB, ~2.5 min), then unpacks it to `/srv/n9-rootfs` (refuses a non-empty target without `FORCE=1`) and copies `build/modules`. Overlay `rootfs/overlay/`: watchdog units, a udev rule making every `mmcblk*` read-only, `systemd-gpt-auto-generator` masked, empty fstab, `resolv.conf` → 192.168.2.14, no-recommends, `C.UTF-8` locale. Root: SSH key only (`build/authorized_keys`), password locked. |
| Kernel | `build-kernel.sh` now builds and installs modules to `build/modules` (828 modules; udev loads them). Added `AUTOFS_FS`, `BPF_SYSCALL`, `CGROUP_BPF`, `RTC_DRV_TWL4030`, `net.ifnames=0`. **`build/zImage-n9-v5` (= `build/zImage-n9`, build #6, commit a411fc8) is the current image**: v4 without `MTD_BLOCK`. Booted 22:48: no `/dev/mtdblock*`, all eMMC `ro` = 1, `running`, 0 failed, 36 s to userspace. Its modules are in the NFS root. |
| Host | `sudo host/n9-nfs-setup.sh` (re-runnable): export, `nfs-server`, and the NM dispatcher `host/90-n9-docker-forward`. **Docker's iptables `FORWARD` policy DROP blocked NM's shared-mode NAT** (its accept rules are in another nftables table and can't override a drop). The dispatcher adds two `DOCKER-USER` accepts for 192.168.2.0/24 on the `n9-usb` interface at every "up". |
| Exit checks | multi-user (`running`, 0 failed): ✅. SSH: ✅. `apt update` through NAT: ✅ (643 kB/s; 0 upgrades pending). Journal: no N9-basics errors; the known items are below. Watchdog handover: v4 ran ~22 min and v5 ~6 min in Debian with no reset (`build/hw/07-uptime-debian.log`). **The 1 h Debian uptime test was stopped at 6 min on purpose** (OLED burn-in worry, see [Phone](../history.md#phone)); the watchdog path is the same busybox applet that passed 1 h in Phase 1a, so it is deferred, not failed. |

Debian SSH (own host key, stored under the alias `n9-debian`):
`ssh -o UserKnownHostsFile=build/reference/known_hosts_debian -o HostKeyAlias=n9-debian root@192.168.2.15`.
The rescue system keeps its alias `n9-rescue` in `build/reference/known_hosts`.

Journal items seen in Debian (none block milestone 1):
- `onenand_do_lock_cmd: block = 0..78, wp status = 0x1` (0..32 in the first Debian boots; every
  2026-12-17 boot shows 0..78; why the range grew is not checked): at probe the driver tries to unlock every
  block; the low blocks (≈ NOLO + CAL) are **lock-tight** (set by NOLO, only cleared by a power
  cycle), so the unlock fails. Nothing is written; it is extra hardware protection.
- `pam_env: Unable to open env file: /etc/default/locale` on every SSH login: in the trixie
  tarball `/etc/default/locale` is a symlink to `../locale.conf`, which does not exist, and the
  overlay's `etc/default/locale` (`LANG=C.UTF-8`) did not land. Cosmetic; fix in the overlay
  (probably ship `etc/locale.conf`) on the next rootfs change.
- `nokia-bluetooth: Direct firmware load for nokia/ti1273.bin failed`: Phase 2 (the harvested
  firmware is under `firmware/`).
- `st-accel-i2c 2-001d: lis3lv02dl_accel: WhoAmI mismatch (0x3b)`: the N9's part answers 0x3b
  (that is LIS302DL's ID). **This unit's accelerometer is broken (owner)**, so the ID may be
  garbage from the faulty part; deferred to a later phase on the owner's second N9.
- `mtdblock` devices existed under v4 (built in); set read-only by hand on the live system, gone
  in v5.
- Modules in `/usr/lib/modules/…/build` point to `/work/build/kernel` (container path; harmless).
- After replacing modules over NFS while udevd runs, `.nfs*` placeholders stay until it restarts.
