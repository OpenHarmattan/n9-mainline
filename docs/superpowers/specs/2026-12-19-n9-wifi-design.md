# N9 Wi-Fi: design (short)

Date: 2026-12-19. Approved by the owner in conversation ("that sounds right").

## Intent

Working Wi-Fi on our mainline kernel under plain Debian 13: the WL1271 (WL1273 combo chip, Wi-Fi
part) on SDIO, with the mainline driver. First use is a working network link checked over SSH;
power consumption is measured and recorded, not tuned (power is the suspend phase's job, as for
Bluetooth Stage 3).

## Goals

- `wlcore`/`wl12xx_sdio` probe on the N9; `wlan0` appears with a stable, real MAC address.
- Proven on hardware: scan, connect to the owner's WPA2 network, ping and a throughput test,
  interface down/up, module unload/reload.
- Idle current with Wi-Fi associated, read from the battery gauge, recorded next to the
  reference port's ~120 mA observation (stock: ~10 mA).

## Non-goals

- Low idle power, power-save tuning, WoWLAN, suspend.
- AP mode, P2P, multi-role firmware, 5 GHz checks beyond what a scan shows.
- Nokia's old out-of-tree `wl1271` driver or stock's 2011 firmware.
- Making Wi-Fi the default development link (USB ECM + NFS root stays).

## Anti-goals

- **Nothing written to the phone's storage.** The calibration comes from the existing CAL backup
  (`backups/n9-20261216-200141/onenand/mtd1-config.nanddump`), not from the phone.
- **The Wi-Fi password never lands in the repo or in session logs.** The owner types it on the
  phone; scripts never echo or capture it.

## Constraints

- Safety rules as in `docs/HANDOFF.md` (RAM boot only, OneNAND read-only, LOCAL patch last).
- Upstream-first: the DT change is written as an upstream patch (not sent; upstreaming deferred).
- OLED burn-in: short session.
- Firmware: the mainline driver requires wl127x firmware >= 6.3.10.x.133
  (`WL127X_*_SR_VER` in `wl12xx.h`); linux-firmware's `wl127x-fw-5-sr.bin` is 6.3.10.0.142
  (TI's last), Debian package `firmware-ti-connectivity` (non-free-firmware).

## Approaches

1. **Mainline driver, linux-firmware, this phone's CAL calibration (picked).** One DT patch,
   kernel config, rootfs files. Fits the mainline goal and upstream. Risk: the reference port
   measured ~120 mA idle with this combination.
2. **Nokia's old `wl1271` driver + stock firmware (as the reference port ended up).** Low idle
   power proven there, but out-of-tree, needs nl80211 testmode and Harmattan's `wl1271-cal` to
   push the NVS. Against the project goal. Not chosen.
3. **Mainline driver with stock's generic `wl1271-nvs.bin` or linux-firmware's placeholder NVS.**
   Simpler, but not this unit's radio calibration. Fallback only, if the CAL block cannot be
   turned into a valid NVS.

## The design

- DT, in `omap3-n9.dts`, from the reference port (`external/linux_mainline_rm696`, checked
  against stock's `board-rm696-peripherals.c`): `mmc3_pins` (MMC3 on mode 3 of mcspi1_cs1/cs2 and
  the eMMC's unused dat4-7), `&mmc3` enabled with `vmmc-supply = <&vwlan_fixed>`, 4-bit,
  non-removable, `cap-power-off-card`, child `wifi@2` `ti,wl1271` with the GPIO 42 interrupt
  (`IRQ_TYPE_LEVEL_HIGH`) and `ref-clock-frequency = <38400000>`; `&vwlan_fixed` at 1.8 V with a
  70 ms startup delay. New patch 0035 before the LOCAL one (LOCAL -> 0036). Kernel v30.
- Kernel config pinned in `n9.config`: `CONFIG_WLCORE=m`, `CONFIG_WLCORE_SDIO=m`,
  `CONFIG_WL12XX=m` (cfg80211/mac80211 stay `=m`).
- Rootfs: `firmware-ti-connectivity`, `iw`, `wpasupplicant`, `iperf3`. This phone's NVS,
  extracted from the CAL backup's `wlan-nvs-t1` block on the host, installed as
  `/lib/firmware/updates/ti-connectivity/wl127x-nvs.bin` (searched before the package's
  placeholder).
- One hardware session with a script in the style of `scripts/touch-test.sh`, logging to
  `build/hw/wifi-*`: probe/firmware lines, MAC, scan, connect, ping, iperf3 against the host,
  down/up, rmmod/modprobe, idle current over a few minutes associated and with Wi-Fi off.

## Left to the builder

- The CAL record format and how `wlan-nvs-t1` maps to the NVS layout the driver accepts (size
  checks in `wlcore`); whether `WLAN_ID` holds the MAC and whether the MAC reaches `wlan0` from
  the NVS or the chip's fuse; if the NVS has no MAC, how to give `wlan0` the CAL one.
- How the owner enters the network: `wpa_passphrase` on the phone into a root-only config, or
  equivalent, as long as the password stays off the host.
- Whether the throughput test runs over Wi-Fi to the host (host on the same network) or to
  another machine.
