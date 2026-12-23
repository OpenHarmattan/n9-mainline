# Nokia N9 (RM-696): mainline kernel + Debian 13 research notes

Date: 2026-12-16. Status: research only. Nothing has been built yet.

Kernel versions today (kernel.org): mainline 7.4-rc7, stable 7.3.9, longterm 6.18.68 / 6.12.122.
Debian 13 "trixie" is stable. Its own kernel is 6.12 LTS.

---

## 1. Goal, as understood

- A **mainline** Linux kernel on the N9, done upstream-first. Moving to a new kernel release should
  mean rebasing a small patch stack, and ideally nothing at all once the work is upstream.
- A **real Debian 13** system on top: Debian's toolchain (GCC 14), Debian's own archive, apt upgrades.
- **Milestone 1:** a bare system boots on the new kernel.
- Later: touchscreen and the rest of the phone.
- **Decided 2026-12-16:** target a fully working **plain Debian 13** first. The Harmattan-specific
  UI and packages come much later, if at all (see §10).

---

## 2. Platform facts

| Item | Value |
|---|---|
| SoC | TI OMAP3630, **HS (high-security) part**, one Cortex-A8 core up to 1 GHz, VFPv3 + NEON |
| RAM | 1 GB at 0x80000000 |
| GPU | PowerVR SGX530 |
| PMIC | TWL5031 (TWL4030 family; DT `compatible = "ti,twl5031"`) |
| eMMC | on mmc2. p1 = MyDocs (FAT), p2 = Harmattan root (ext4), p3 = /home (ext4) |
| OneNAND | 512 MiB: NOLO, CAL, kernel and other partitions (table below) |
| Board DTs (mainline) | `arch/arm/boot/dts/ti/omap/omap3-n9.dts`, `omap3-n950-n9.dtsi` (written by Aaro Koskinen) |

### OneNAND layout (mainline DT, "corresponding to Nokia's MeeGo 1.2")

| Label | Offset | Size | Notes |
|---|---|---|---|
| bootloader | 0x00000000 | 1 MiB | NOLO. **Never write.** |
| config | 0x00100000 | 2.75 MiB | CAL: per-device calibration (Wi-Fi NVS, BME, secure storage). **Never write.** Back it up. |
| kernel | 0x003c0000 | **16 MiB** | No tight size limit. The N900's kernel partition is only 2 MiB. |
| log | 0x013c0000 | 2 MiB | |
| var | 0x015c0000 | ~458 MiB | |
| moslo | 0x1e000000 | 32 MiB | |

---

## 3. Boot chain

- **NOLO** (Nokia's bootloader, in OneNAND) boots the kernel from the `kernel` partition. It can
  also take a kernel over USB from a PC and boot it from RAM, writing nothing:
  `0xFFFF -m kernel:<zImage> -l -b ["<cmdline>"]`. pali/0xFFFF supports RM-696 (`src/device.c`).
  The reference port uses exactly this route.
- NOLO passes **ATAGs, not a device tree**. So the image is a zImage with the DTB appended
  (`CONFIG_ARM_APPENDED_DTB=y`, `CONFIG_ARM_ATAG_DTB_COMPAT=y`). NOLO's command line, or the one
  given to 0xFFFF, is merged into `/chosen`.
- NOLO boots **unsigned** kernels; Harmattan then runs in "open mode". That matters only if we
  boot Harmattan on our kernel.
- **NOLO R&D flags** (from 0xFFFF `src/nolo.c`): `no-omap-wd`, `no-ext-wd`, `no-lifeguard-reset`,
  `serial-console`, `no-usb-timeout`, `sti-console`, `no-charging`, `force-power-key`.
  `0xFFFF -R 1` turns on R&D mode and `-F <flags>` sets the flags. The Maemo Leste N9 page uses
  `-F no-omap-wd,no-ext-wd,no-lifeguard-reset` when booting other kernels.
- **Watchdogs.** NOLO leaves the OMAP WDT (wdt2) and the TWL watchdog running. Mainline has
  `omap_wdt` and `twl4030_wdt`. Build both in and keep them fed (systemd, or a small daemon for
  two devices). postmarketOS needed a "watchdog-kick" package for the N9/N950. The R&D flags are
  the fallback.
- **Recovery.** None of this touches NOLO, so a RAM boot from the PC is always possible. Keep the
  stock image `DFL61_HARMATTAN_40.2012.21-3.480.04.1_PR_LEGACY_480_ARM_RM-696_PRD_signed.bin`
  for a full reflash.

### Dual boot (later decision)

- Option 1: flash our kernel into the `kernel` partition. Debian then boots on its own and
  Harmattan is gone unless it is booted another way.
- Option 2: flash a small mainline "loader" kernel + initramfs that shows a menu and kexecs
  either Debian's kernel or Harmattan's 2.6.32. ubiboot does this, but 2.6.32-based. kexec into
  Harmattan needs its ATAGs (`/proc/atags`). Its "openmode_l2fix" kernel hints at L2-cache
  trouble after kexec on HS parts. This is a research item.
- Option 3: keep the stock kernel flashed and RAM-boot Debian from a PC. Fine for development,
  useless for daily use.

---

## 4. Debugging without a serial port

- No source documents UART pads on the N9 (the N900 and N950 have them). NOLO has a
  `serial-console` R&D flag, but nobody has published where the pads are.
- **Primary channel: USB gadget network + SSH from an initramfs.** The reference port does this
  with dropbear on 192.168.2.15 (Harmattan SDK convention), host at 192.168.2.14, RNDIS/ECM.
- **ramoops/pstore** in reserved RAM (reference port: `ramoops@8f000000`, 512 KiB, console
  256 KiB + 128 KiB records). A crash log survives a warm reset and the next boot of a good
  kernel reads it from `/sys/fs/pstore`.
- **Display console** (omapdrm + fbcon) once the panel works.
- `panic=10`, plus the `debug::sleep` GPIO LED (gpio92, already in the mainline DT) on a
  heartbeat trigger as a "kernel is alive" sign. Whether that LED is visible from outside still
  needs checking.
- **Early bring-up trick:** an initramfs that only sets up the USB gadget and starts dropbear.
  If USB networking appears, the kernel is alive.

---

## 5. Hardware map

"Upstream DT" = whether mainline `omap3-n9.dts` / `omap3-n950-n9.dtsi` already describes it.

| Function | Part / wiring | Mainline driver | Upstream DT | Work for us | Phase |
|---|---|---|---|---|---|
| CPU, clocks, idle | OMAP3630 HS | mach-omap2, ti-sysc, cpufreq-dt | yes | Boots. PM/off-mode needs HS-3630 fixes (see §6). | 1→3 |
| eMMC | mmc2 | omap_hsmmc (+ `hsmmc2_internal_input_clk` quirk for N9/N950) | yes | none | 1 |
| USB OTG | musb + twl4030-usb PHY | musb, configfs gadget | yes | Gadget networking. Reference has musb fixes (replug, unbind panic, RX FIFO flush). | 1 |
| Watchdogs | wdt2, TWL | omap_wdt, twl4030_wdt | yes | Build in and feed. | 1 |
| Keys | power, volume | twl4030-pwrbutton, twl4030-keypad | yes (N9 volume keymap) | none | 1 |
| **TWL BCI charger** | TWL5031 has a *BCC*, not a TWL4030 BCI | twl4030_charger (no TWL5031 handling) | **enabled via twl4030.dtsi** | **Disable from day one.** The reference port does. | 1 |
| Display | SMD "Pyrenees", 480x864 frame (854 rows shown), DSI command mode, 2 lanes, TE gpio62, reset gpio87, vpnl=vmmc2, vddi=vio | omapdrm + `panel-dsi-cm` (knows taal, himalaya, droid4; **not pyrenees**) | **no** (N950's himalaya only) | Add pyrenees data to the DRM panel-dsi-cm + DT. Reference and 2017 patches give timings and pins. | 2 |
| Touchscreen | Atmel maXTouch, i2c2 @0x4b, irq gpio61 (`gpio2 29`, falling), reset gpio81 (`gpio3 17`, active low), vdda=vaux1, vdd=vio | atmel_mxt_ts | **no** | DT node. Protocol B (mainline default; protocol A was only for Harmattan's X). Config sits in the chip's NVRAM. Nokia's `RM-696_Pyrenees_SMD_*.bin` is the backup. A 2017 note says muxing gpmc_nbe1→gpio_61 broke it. | 2 |
| Wi-Fi | TI WL1273 (wl127x), SDIO on **mmc3**, irq gpio42, VWLAN gpio (vwlan_fixed, 1.8 V, 70 ms), 38.4 MHz ref clock | wlcore / wl12xx | **no** (N950 has an SPI variant) | DT (reference has the mmc3 node). Firmware `wl127x-fw-5*.bin` from linux-firmware. NVS from CAL (`wlan-nvs-t1`). **The reference port used Nokia's old driver, so mainline wlcore on the N9 is unproven.** | 2 |
| Bluetooth | TI1273 on UART2, H4+ | hci_nokia (serdev) | yes (`ti,wl1271-bluetooth-nokia`) | Firmware `nokia/ti1273.bin` (Harmattan has le/prele variants per chip version). 8250_omap fixes for 3.69 Mbaud. | 2–3 |
| Charger | bq24153 at i2c-2 0x6b, behind the TWL5031 BCC's VBUS switch and watchdog (driven from userspace by BME in Harmattan) | bq2415x_charger (`ti,bq24153`) | no | DT. Charger detection through twl4030-usb (`ti,usb-charger-detection`). TWL5031 BCC charger-type detection is not in mainline. | 2 (**must**) |
| Battery | **bq27521 gauge at i2c-2 0x55** (corrected 2026-12-17; voltage, current, temperature, no state of charge unconfigured). TWL5031 MADC also has BSI. | bq27xxx (`ti,bq27521`) | no | DT node + OCV-based state of charge. See the 2026-12-17 charging design. | 2 |
| Modem | Nokia BB5 over SSI/HSI | omap_ssi, ssi_protocol, cmt_speech, nokia-modem (`nokia,n9-modem`) | yes | Reference has 7+ HSI/phonet fixes. Userspace: oFono isimodem; call audio via cmt_speech. | 3 |
| Audio | TWL5031 codec (McBSP3); TLV320DAC33 (McBSP2) → TPA6140A2 amp; WL1273 (McBSP4) for BT SCO/FM | twl4030 codec, tlv320dac33, tpa6130a2 (has a TPA6140A2 compatible) | no | Sound card in DT (audio-graph/simple card) or a clean port of Nokia's dfl61 machine driver. Jack/ECI later. | 3 |
| Accelerometer | i2c3 @0x1d | lis3lv02d (`st,lis3lv02d`) | yes | none | 2 |
| Magnetometer | AK8975, i2c3 @0x0f | ak8975 (IIO) | yes | none | 2 |
| ALS / proximity | APDS-990x, @0x39, irq gpio83 | **removed from mainline 2026-04-27** ("misc: Remove old APDS990x driver"), never had DT | no | **Corrected 2026-12-23: mainline `tsl2772` supports it, no new driver.** The 2017 "add DT" + "convert to IIO" patches are a starting point. | 3 |
| Notification LED | LP5521 | leds-lp5521 | no | DT | 3 |
| Vibra | ? (Nokia driver in the reference port) | ? | no | Identify the part. | 3 |
| Camera | OMAP3 ISP. Main: SMIA (imx125 or Toshiba jt8ew9). Front: tcm8500md. Lens AD58xx, flash AS3645A @0x30. | omap3isp, ccs, as3645a | partial (`nokia,smia` @0x10, as3645a) | Large job. Last. | 4 |
| GPU | SGX530 | **none in mainline**. Mesa's PowerVR driver is Rogue-only. | — | openpvrsgx kernel driver (active; branches up to `pvrsrvkm-7.4-rc2`) + TI's binary armhf user libs, or software rendering. | 4 |
| NFC (PN544), GPS (BCM4751), DSP (tidspbridge), FM, TV-out | — | mixed / removed | — | Out of scope for now. | — |

---

## 6. The reference port (zsavajji/rm696_mainline_port)

- Repos: `zsavajji/rm696_mainline_port` (build kit and docs), `zsavajji/linux_mainline_rm696`
  (branch `rm696`), `zsavajji/pvr_sgx_rm696`.
- Linux **6.18.55 + ~280 commits**, one change per commit. **Unmodified Harmattan PR1.3
  userspace.** Release candidate, flashed on one test phone since 2026-10-18.
- Nokia's drivers are forward-ported where Harmattan needs them: omapfb instead of omapdrm, SGX
  with Harmattan's DDK through omaplfb, Nokia's wl1271 (`CONFIG_WLCORE` is off), dfl61 audio,
  Nokia's smiapp and camera stack, tidspbridge, BME, touch protocol A, and Nokia ioctls/sysfs
  paths. **These are the opposite of what we want** (omapdrm, mainline drivers, standard interfaces).
- **What we should take from it:**
  1. Proof that NOLO RAM boot with an appended DTB and built-in initramfs works on this model.
  2. Real **mainline bug fixes**, worth cherry-picking and upstreaming:
     - HS-3630 PM: SDRC_POWER restore after OFF (RAM ran ~3x slower after the first CORE OFF);
       secure RAM save/restore at CORE OFF; L2 aux control through the PPA; errata 1.45, 1.85
       and 1.107; the I2C RESETDONE 14 ms spin; oscillator setup time; global software reset on
       reboot, because warm reset ran a TWL sleep script that left the phone dead until a battery
       pull.
     - `clk: ti: mux: no latch bit for composite muxes`.
     - musb: no context restore the controller kept, no RX FIFO flush on queue, no callbacks
       into an unbinding gadget. Also `phy-twl4030-usb` VBUS_OFF.
     - HSI/omap_ssi_port and phonet/pep fixes; `netlink` dump fix.
     - 8250 / 8250_omap: TX runtime-PM leak; RTS after the EFR write (BT at 3.69 Mbaud).
     - wlcore runtime-PM leaks; mac80211 -128 dBm country element.
  3. Exact hardware data: panel timings and rotation, pins and GPIOs, the Wi-Fi SDIO wiring, the
     firmware file list.
  4. Config ideas: `VMSPLIT_3G_OPT` without `HIGHMEM`, which puts all 1 GB in lowmem. That matters
     because arm32 highmem is being phased out of the kernel. Also `SMP=n` (single core), a
     ramoops layout, and a check that every config-fragment line survives into `.config`.
- Firmware it loads from the Harmattan root (we must harvest, never redistribute):
  `ti1273*.bin` (BT), `wl1271-fw.bin` (old WLAN fw, not for mainline wlcore),
  `radio-wl1273-fw.bin`, `smiapp-sensor-*.bin`, `/usr/share/mxt-config/configs/RM-696_Pyrenees_SMD_ES40_V1_6.bin`,
  `omap3_pa*_958.bin` (secure world), DSP images. Per-device data in CAL: `wlan-nvs-t1`, camera NVM.

Other prior art:
- Mainline DT: N9 has the modem, BT, accelerometer, magnetometer, smia camera, as3645a, keys,
  OneNAND and eMMC. No display, touch, Wi-Fi or audio.
- postmarketOS `linux-nokia-n9` stopped at 4.17-rc4. Maemo Leste's N9 status is "TODO"; its
  N950 page is at Linux 4.16. parazyd/arm-sdk has 2017–2018 N9 patches (pyrenees DT,
  touchscreen, apds990x DT+IIO).

---

## 7. Debian side

- **armhf, not armel.** The Cortex-A8 has VFPv3 and NEON, and armhf's baseline (ARMv7, VFPv3-D16,
  Thumb-2) fits it. armel is a soft-float ARMv5 baseline, slower, and **trixie is armel's last
  release** (dropped for forky). No removal of armhf from forky has been announced, but 32-bit
  Arm is under pressure. Trixie is supported to ~2028, LTS to ~2030.
- The only argument for armel would be running Harmattan's closed binaries (armel softfp, built
  against Harmattan's glibc and Qt 4.7). See §10.
- **Rootfs build:** `mmdebstrap --arch=armhf trixie` on the PC, using qemu-user binfmt.
- **Kernel packaging:** `make bindeb-pkg` → `linux-image-*` .deb. Then flash-kernel (it has an
  MTD-kernel + DTB-append mode; check the exact db fields) or a small postinst hook writes the
  zImage+DTB into the OneNAND `kernel` partition. That makes kernel updates a normal `apt upgrade`.
  Host the kernel and N9 helper packages in a small apt repo.
- **Where Debian's root lives:** (a) NFS root over USB for early development, with nothing written
  to the phone; (b) a new eMMC p4 carved out of MyDocs (FAT, so back up and recreate); (c) take
  over Harmattan's p2.
- systemd is fine (the kernel is new). 1 GB RAM is fine for a console and a light GUI; modern web
  browsers will struggle.

---

## 8. Graphics reality

- The display does **not** need the GPU. omapdrm scans out, rendering is in software (pixman has
  NEON paths), and 854x480 is small. This covers a console, X11 or a light Wayland compositor.
- SGX530 3D: no open userspace exists. Acceleration means the openpvrsgx kernel driver plus TI's
  closed armhf DDK libraries (old GLES2, frozen). Optional and late.
- Harmattan's SGX libraries are armel and tied to omapfb, so they won't work on armhf with omapdrm.

---

## 9. Risks, ranked

1. **Blind early boot** (no serial). Mitigation: USB SSH from the initramfs, ramoops, and a
   known-good kernel to read the logs.
2. **Charging.** Until bq24153 + battery support work, Debian cannot charge the phone, and the
   battery is not removable. So: charge in Harmattan, and during development **leave the stock
   kernel in OneNAND and only RAM-boot**. Disable the TWL4030 BCI driver.
3. **HS OMAP3630 quirks**: secure-only registers (ACTLR/L2, PPA calls) and off-mode PM. First boot
   works per the reference; good battery life is deep work. Check that L2 is on after boot,
   because performance depends on it.
4. **Pyrenees panel on omapdrm** (DSI command mode, manual update, TE).
5. **Wi-Fi on mainline wlcore** with the CAL NVS is unproven on the N9.
6. **GPU**: blobs or nothing.
7. **Debian 32-bit beyond trixie.**
8. **Data loss** from eMMC repartitioning. Mitigation: full eMMC + OneNAND backups first.

---

## 10. Open questions

1. ~~Userspace end state.~~ **Decided 2026-12-16: plain Debian 13 first.** The Harmattan
   UI/packages come "WAAAY later". Consequences:
   - **armhf**;
   - no Qt 4, Qt SDK or Scratchbox needed;
   - closed Harmattan binaries don't matter;
   - GPU acceleration is optional.
2. Keep Harmattan (dual boot) or Debian only? Not needed for milestone 1.
3. Is opening the phone to hunt for UART pads acceptable? (Assumed: no.)

---

## 11. Phased plan (draft)

**Phase 0: prep and safety**
- Host: Debian 13 build container (Docker is available) with `crossbuild-essential-armhf`, bc,
  bison, flex, libssl-dev, device-tree-compiler, mmdebstrap and qemu-user-static. Build 0xFFFF
  (libusb-compat) and add a udev rule for 0421.
- Phone (Harmattan, developer mode, SSH):
  - Record `/proc/cmdline` (NOLO's), `/proc/mtd`, the partition table, `dmesg`, `/proc/cpuinfo`
    and the NOLO version.
  - Back up: all OneNAND partitions (nanddump), especially `config`/CAL, eMMC p2/p3 images, and
    p1 contents.
  - Harvest `/lib/firmware`, the mxt config and the CAL blobs (Wi-Fi NVS).
- Optional: RAM-boot the reference port's read-only test image once, as a known-good baseline.

**Phase 1: Milestone 1**
- 1a. Latest mainline (7.4 is days away), `omap2plus_defconfig` + `n9.config` fragment.
  - Built in: appended DTB / ATAG compat, eMMC, ext4, musb gadget (ECM/RNDIS), both watchdogs,
    pstore/ramoops, devtmpfs, initramfs.
  - DT changes: ramoops reserved memory, BCI charger disabled.
  - Initramfs: busybox + dropbear + gadget setup + a watchdog feeder.
  - Exit: `ssh root@192.168.2.15` on the 7.x kernel. eMMC visible read-only. Up for 1 h with no
    watchdog reset. Harmattan boots as before afterwards.
- 1b. Debian 13 armhf minimal rootfs (systemd, openssh-server, a USB gadget network unit), over
  NFS from the PC first, eMMC later.
  - Exit: Debian reaches multi-user, `apt update` works through the PC's NAT, and SSH works.

**Phase 2: core hardware with mainline drivers and upstreamable patches**
- Display (pyrenees in panel-dsi-cm, omapdrm, fbcon), touch, keys, charger + battery, Wi-Fi, BT,
  accelerometer and magnetometer, cpufreq/cpuidle.
- Send DT and panel patches to linux-omap / dri-devel as they stabilise.

**Phase 3: phone functions and UI**
- Audio, modem (oFono), LED, vibra, ALS/proximity driver, suspend/off mode (port the HS-3630
  fixes), and the UI direction from §10.

**Phase 4: polish**
- Camera, GPU (optional), the boot decision (flashed kernel or loader), flash-kernel integration,
  an apt repo, and a reproducible image builder.

---

## Sources

- Reference port: https://zsavajji.github.io/rm696_mainline_port/ (install, build, kernel,
  status, rescue, display, power, gpu, modem, audio, removed, firmware, performance, bluetooth),
  https://github.com/zsavajji/rm696_mainline_port (UNPORTED.md, FIRMWARE.md, NOTES.md on
  `master`), https://github.com/zsavajji/linux_mainline_rm696 (`rm696`: `omap3-n9.dts`,
  `arch/arm/configs/rm696.config`), https://github.com/zsavajji/pvr_sgx_rm696
- Mainline: torvalds/linux `arch/arm/boot/dts/ti/omap/omap3-n9.dts`, `omap3-n950-n9.dtsi`,
  `omap3-n950.dts`, `twl4030.dtsi`; `drivers/gpu/drm/panel/panel-dsi-cm.c`;
  `drivers/power/supply/{bq2415x_charger,rx51_battery,twl4030_charger}.c`;
  `drivers/bluetooth/hci_nokia.c`; `drivers/hsi/clients/nokia-modem.c`;
  `arch/arm/mach-omap2/{pdata-quirks,omap-secure}.c`; commit 9c4829462353 (APDS990x removal)
- 0xFFFF: https://github.com/pali/0xFFFF (`src/device.c`, `src/nolo.c`, doc/)
- Maemo Leste: https://leste.maemo.org/Nokia_N9, https://leste.maemo.org/Nokia_N950
- postmarketOS packages: https://pkgs.postmarketos.org/package/master/postmarketos/armhf/linux-nokia-n9
- parazyd/arm-sdk N9 patches: https://github.com/parazyd/arm-sdk/tree/master/extra/patches/linux-n9-patches
- openpvrsgx: https://github.com/openpvrsgx-devgroup/linux_openpvrsgx
- Debian: https://www.debian.org/releases/testing/release-notes/issues.en.html,
  https://lists.debian.org/debian-arm/2025/08/msg00016.html
- Kernel versions: https://www.kernel.org/releases.json
- LKML, N950 boot/serial debugging (2017): https://lkml.iu.edu/hypermail/linux/kernel/1710.3/02104.html
