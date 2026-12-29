# Mainline Linux on the Nokia N9

Running current mainline Linux and plain Debian on the Nokia N9 (RM-696, TI OMAP3630), a phone from
2011 that shipped with MeeGo Harmattan and Linux 2.6.32.

- **Kernel:** Linux 7.4 plus the patches in [`kernel/patches/`](kernel/patches). They are written to go
  upstream, except the ones marked `LOCAL`. None have been sent yet. The full source with the patches applied
  is in [OpenHarmattan/linux](https://github.com/OpenHarmattan/linux).
- **System:** Debian 13 "trixie" armhf, from the normal Debian repositories.
- **Boot:** over USB into RAM. The phone's own Harmattan stays installed and untouched.

**This is a work in progress for people who like to tinker, not something to use as a daily phone.**
Everything has been tested on one single N9.

## What works

| Part | State |
|---|---|
| Display | Works, drawn by the CPU (no GPU) |
| Touchscreen, volume and power keys | Works |
| Battery gauge, USB charging | Works |
| Wi-Fi | Works |
| Bluetooth | Keyboards, speakers, file transfer and networking work; no call audio |
| Speaker, microphone, headphones, plug detection | Works |
| Modem | 2G registration, SMS, mobile data and incoming calls with sound work, using a patched oFono. The other side may hear an echo. Outgoing calls are untested |
| Notification LED, vibration | Works |
| Light, proximity and magnetic sensors | Works |
| CPU frequency scaling and idle | Works, but idle draws about 16-19 mA; Harmattan manages 3 mA |
| Desktop | A temporary LXQt session for testing |
| Accelerometer | Untested: the sensor in the test phone is broken |
| Suspend / OFF mode, GPU, cameras, NFC, GPS, FM radio, TV out | Not working yet |

Debian currently runs from the PC over the USB cable (NFS), so the phone needs the PC.

## Before you try it

- **Back up the phone first.** The calibration data in it is unique to your phone and cannot be replaced. With
  developer mode on and the phone connected in SDK mode, or over Wi-Fi with its address as an argument:

  ```sh
  DEVEL_SU_PASSWORD=... scripts/backup-phone.sh        # rootme, unless you changed it
  ```

  It copies the flash, the eMMC and the stock firmware files, and needs about 16 GB. **Trust it only if it ends
  with "Backup complete".** This version of the script has been tested against a simulated phone only, so check
  the files yourself as well. Restoring has never been tried.
- **Never write to the `bootloader` or `config` partitions.** The kernel here marks them read-only.
- **Do not flash these kernels.** Only the RAM boot below is tested.
- There is no warranty. You do this at your own risk.

## Building and booting

You need a Linux PC with:

- Docker, NetworkManager, an NFS server, and qemu-user binfmt support for ARM
- git, make, a C compiler and the old libusb 0.1 headers for the flasher (`libusb-compat` on Arch,
  `libusb-dev` on Debian)
- an SSH key
- `zstd`, only for the test desktop

The PC gets the address 192.168.2.14 and the phone 192.168.2.15.

These steps come from the scripts and have only been used on the developer's PC, so expect some rough
edges.

1. Get the flasher and the kernel source, with the patches applied:

   ```sh
   git clone https://github.com/pali/0xFFFF external/0xFFFF
   make -C external/0xFFFF
   scripts/kernel-prepare.sh
   ```

2. Choose the SSH keys that may log in, then build the kernel:

   ```sh
   mkdir -p build
   cat ~/.ssh/*.pub > build/authorized_keys
   scripts/dev.sh scripts/build-kernel.sh
   ```

   This makes `build/zImage-n9` (starts Debian) and `build/zImage-n9-rescue` (a small rescue system
   that needs no Debian).

3. Set up the PC. Read the files in `host/` first. The last command exports `/srv/n9-rootfs` to the phone, turns
   on the NFS server at every boot, and installs a NetworkManager script that lets the phone through Docker's
   firewall. Its header says how to undo this:

   ```sh
   sudo install -m644 host/60-nokia-n9.rules /etc/udev/rules.d/
   sudo udevadm control --reload
   sudo install -m600 host/n9-usb.nmconnection /etc/NetworkManager/system-connections/
   sudo nmcli connection reload
   sudo host/n9-nfs-setup.sh
   ```

4. Optional, for calls and the modem: `scripts/build-ofono.sh` and `scripts/build-callaudio.sh`.

5. Bluetooth firmware and Wi-Fi calibration come from the backup of your own phone. Nokia's files are not
   included here and must not be added. Without them, Bluetooth does not work and Wi-Fi is not calibrated:

   ```sh
   mkdir -p firmware build/wifi
   cp backups/n9-*/firmware-stock.tar.gz firmware/
   python3 scripts/wifi-nvs.py backups/n9-*/onenand/mtd1-config.nanddump build/wifi/wl127x-nvs.bin
   ```

   This expects exactly one backup in `backups/`.

6. Build and install Debian:

   ```sh
   scripts/build-rootfs.sh all
   ```

7. Start the boot script, then connect the powered-off phone over USB:

   ```sh
   scripts/boot.sh
   ```

   Debian answers after about a minute. Accept its key the first time, as the test scripts need that too:

   ```sh
   ssh -o UserKnownHostsFile=build/reference/known_hosts_debian -o HostKeyAlias=n9-debian root@192.168.2.15
   ```

   To try only the rescue system, use `scripts/boot.sh build/zImage-n9-rescue`. It has the same address but its
   own key:

   ```sh
   ssh -o UserKnownHostsFile=build/reference/known_hosts -o HostKeyAlias=n9-rescue root@192.168.2.15
   ```

**Do not share your built images or root file system.** They contain your SSH public keys and host keys,
and possibly Bluetooth keys, firmware and data from your phone.

## What is where

| Folder | Contents |
|---|---|
| `kernel/` | Patches, configuration, base version, debug patches, and series prepared for upstream |
| `initramfs/` | The rescue system built into the kernel |
| `rootfs/` | Files and programs added to Debian |
| `scripts/` | Build, boot and test scripts |
| `host/` | Setup files for the PC |
| `docker/` | Build containers |
| `tools/` | A small test program for the phone |
| `docs/` | Current state, hardware notes, decisions, designs and plans |

Start with [`docs/HANDOFF.md`](docs/HANDOFF.md) for the current state and next steps, and
[`docs/hardware/`](docs/hardware/README.md) for what was found out about each part of the phone. The project
was called `n9-refresh` at first, so older notes may use that name. Much of the code and documentation is written with Claude, an AI assistant, and tested on
the real phone.

## Plans

Next are better power saving, the cameras and the remaining hardware. The long-term goal is to bring
the Harmattan interface back on Qt 6.

## Thanks

- [zsavajji](https://github.com/zsavajji/rm696_mainline_port), whose N9 port was the main reference. Several
  patches here build on its findings, and some on commits from its
  [kernel tree](https://github.com/zsavajji/linux_mainline_rm696); each patch says so in its description
- Sebastian Matkovich, for the N950 charging work in Maemo Leste
- [Pali Rohár and contributors](https://github.com/pali/0xFFFF), for the 0xFFFF flasher
- Nokia and the maintainers of [libcmtspeechdata](https://gitlab.com/libcmtspeechdata/libcmtspeechdata), and the
  [oFono](https://git.kernel.org/pub/scm/network/ofono/ofono.git) project, for the modem software
- Everyone who brought the N900, N950 and N9 to mainline Linux

## Licence

GPL-2.0-only, see [`LICENSE`](LICENSE), unless a file says otherwise. Patches to other projects follow
the licence of the project they change: Linux and oFono are GPL-2.0, libcmtspeechdata is LGPL-2.1.

This is a community project, not affiliated with or endorsed by Nokia.
