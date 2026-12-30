# Decisions

Who decided what, and why. Add new decisions at the end of the table.

| Date | Decision | By |
|---|---|---|
| 2026-12-16 | Plain Debian 13 first. Harmattan/MeeGo UI and packages come "WAAAY later". | user |
| 2026-12-16 | armhf, not armel. Trixie is armel's last release, the Cortex-A8 has VFPv3/NEON, and no Nokia armel blobs are needed. | follows from the above |
| 2026-12-16 | **Milestone-1 design approved** (all four proposed rows below). | user |
| approved | Latest mainline (7.4 is due within days; stable is 7.3.9; 6.18 LTS stays as a fallback). Config = `omap2plus_defconfig` + a small `n9.config` fragment. | Claude, user approved 2026-12-16 |
| approved | omapdrm + DRM panel-dsi-cm for the display, not omapfb. Mainline drivers only. Every patch written to go upstream. | Claude, user approved 2026-12-16 |
| approved | Build in a Debian 13 Docker container on the host. Rootfs via `mmdebstrap --arch=armhf`. | Claude, user approved 2026-12-16 |
| 2026-12-16 | Kernel base **v7.4-rc7** (7.4 final not released yet); rebase onto v7.4 when it ships (done 2026-12-23). | Claude, following the approved "latest mainline" |
| 2026-12-16 | `ARCH_OMAP2PLUS_TYPICAL` off (it selects HIGHMEM); ECM only in the initramfs (RNDIS built, unused); whole-chip OneNAND partition read-only via a LOCAL DT patch. | Claude, Phase 1a |
| approved | Early Debian root over NFS via USB networking, so nothing is written to the phone. The eMMC location is decided later. | Claude, user approved 2026-12-16 |
| 2026-12-16 | **Boot with a bare `0xFFFF -b`; the kernel forces its built-in cmdline** (`CMDLINE_FORCE`). `0xFFFF -b "<cmdline>"` never reached userspace on NOLO 2.3.6. NOLO's default cmdline (init=, root=, mtdparts=) is ignored, and `MTD_CMDLINE_PARTS` is off so only the read-only DT partitions apply. Phase 1b's NFS root parameters go into `CONFIG_CMDLINE`. | Claude, from hardware results |
| 2026-12-16 | **NFS root is mounted by the initramfs `/init`, not the kernel** (`n9.nfsroot=` in `CONFIG_CMDLINE`): the gadget needs configfs from userspace, so kernel `ip=`/`root=/dev/nfs` can't work. NFSv4.1 over TCP (no rpcbind/mountd). Any failure falls back to the rescue system. Export `/srv/n9-rootfs`, rw, `no_root_squash`, to 192.168.2.15 only. | Claude, Phase 1b |
| 2026-12-16 | Watchdogs in Debian: `n9-watchdog@watchdog{0,1}` units running Debian's busybox `watchdog`; the initramfs feeders stop (magic close) just before `switch_root`. systemd's `RuntimeWatchdogSec` handles only one device; revisit later. | Claude, Phase 1b |
| 2026-12-16 | `MTD_BLOCK` off: omap2plus builds it in, and only NOLO/CAL are read-only in the DT. | Claude, Phase 1b |
| 2026-12-16 | **Accelerometer deferred to a much later phase, on another N9.** The accelerometer on this unit is broken (owner), so the `WhoAmI mismatch (0x3b)` below can't be judged here. Don't spend time on it with this phone. | user |
| 2026-12-17 | **The 1 h Debian uptime test waits for the owner's go-ahead**, even once the display blanks itself. Don't run it until asked. | user |
| 2026-12-17 | omapdrm + panel-dsi-cm **built in** (v14), `modprobe.blacklist=omapdrm` dropped: every boot replaces NOLO's disclaimer early, the rescue initramfs needs no modules, and installed modules can't fall out of step. | Claude, user approved |
| 2026-12-17 | **Landscape console**: `fbcon=rotate:1` in `CONFIG_CMDLINE` (upright with the USB port on the left, volume keys on top; checked on v14-rescue at run time). In v15 onwards. TE deferred. | user |
| 2026-12-17 | **Battery/charging: our own rewrite**, based on the findings of Sebastian Matkovich's N950 Maemo Leste patches and Nokia's GPL `twl5031-bcc.c`, credited in commit messages; his code is not carried (no Signed-off-by obtainable). Design and plan approved. | user |
| 2026-12-17 | **Charging limits**: 500 mA USB input, 4.20 V, 650 mA charge, 100 mA termination; the BCC guard stops at 0-45 degC / 4.30 V. Below what Harmattan used (VOREG 4.32 V, safety register 4.34 V / 950 mA, locked by NOLO). bq2415x fixes as four separate patches (units, safety register, LOW_CHG, VOREG re-assert). | Claude, plan approved by user |
| 2026-12-17 | **Bluetooth: staged on mainline** (bring-up, then speed/robustness, then power), our own code on v7.4; the reference port's Bluetooth commits are notes, credited. Design approved; one plan with Stage 1 firm, Stages 2-3 re-planned from Stage 1's logs. The PC's adapter is the scripted peer; the owner's mouse, keyboard, headphones and speaker for the rest. SCO voice and FM go to later phases. | user (design), Claude (plan) |
| 2026-12-17 | **Phone user `n9`** (uid 1000, SSH key only, lingering) for PipeWire, WirePlumber and obexd, whose user units skip root; WirePlumber's BlueZ seat monitoring off (SSH sessions have no seat). PAN with static addresses 10.77.0.x. | Claude, in the Bluetooth plan |
| 2026-12-21 | **Audio gains fixed in UCM/DT**: SPK_FINE=63 (0 dB), MIC_GAIN=6 (-4 dB), HP_VOL=21 (TPA6140A2 cap, -6 dB); no hardware volume elements, PipeWire adjusts volume in software. Headphones use a small N9 machine driver, not simple-audio-card, because DAC33 needs the 32 kHz sleep clock (clock ID 1) and its driver has no Kconfig prompt. UCM profiles `n9-twl5031` and `n9-dac33`; WirePlumber priority Speaker 900, Headphones 800. | Claude, approved by owner on hardware |
| 2026-12-21 | **Default-sink workaround**: Debian trixie's WirePlumber 0.5.8 `wpctl set-default` is broken on armhf (`Node '<id>' not found`, upstream #773, fixed in 0.5.9). Use `pw-metadata -n default 0 default.configured.audio.sink '{"name":"<node.name>"}'` to switch defaults until a newer package is acceptable. The choice is saved and overrides the priorities; clear it with `pw-metadata -n default -d 0 default.configured.audio.sink`. | Claude, found on hardware |
| 2026-12-21 | **Headphone amplifier fixed in the driver before Task 7** (0051), so the idle-current and regression checks run on the final kernel. No `Fixes:` tag: the shallow kernel clone does not show the commit that introduced it. | Claude, approved by user |
| 2026-12-22 | **LED and vibration**: LP5521 through the LED class at 5 mA or less, vibration as standard `FF_RUMBLE` from our own driver (no Harmattan ABI, no Nokia buffers). No notification daemon in this work. | user |
| 2026-12-22 | **Keep the steady white charging light** (bq24153 STAT). | user |
| 2026-12-23 | **Slow front flash (~2 s) accepted, cause unknown.** Do not chase it. | user |
| 2026-12-23 | **Vibration limits**: generated 153.2 Hz sine at 76 %, no overdrive or braking, at most 1 s on, then a rest at least as long. One strength for every request at first. First live test is one short pulse with the owner present. No thermal rating is known; this stays inside what the stock effects do. | Claude, approved by user |
| 2026-12-23 | **Light/proximity: extend mainline `tsl2772`**, no new driver. | Claude, approved by user |
| 2026-12-16 | MUSB gadget-only (`USB_MUSB_GADGET`) for now, like the reference. Dual-role was never tested with a bare `-b` boot, so it is not known to be broken; revisit when USB host mode matters. | Claude |
| 2026-12-29 | **No custom phone UI.** Long-term goal: Harmattan ported to Qt 6. LXQt is a temporary screen; order: LXQt, a small Qt 6 trial, kernel (OFF mode, cameras), full port. | user |
| 2026-12-29 | **This project focuses on the kernel, OFF mode first.** The Harmattan recompilation for Qt 6 is done by a friend of the owner. Replaces the order above. | user |
| 2026-12-29 | **OFF mode by approach A:** lower L3 right before the WFI in `dpll3-idle.c`. The reference port's L3 scaling is the fallback after one wrong checksum or unexplained reset. Off by default. | user |
| 2026-12-29 | **The N9 reboots with the global software reset** (v51), with the SDRAM in self-refresh first (SPRZ319 advisory 1.51). The DPLL3 reset runs the TWL's sleep script and left the reference phone dead. | user (design), Claude |
| 2026-12-29 | **The OMAP watchdog runs during boot** from v52 on, because one boot of v51 hung where nothing could reset it. | user |
| 2026-12-29 | **OFF mode stages 1 to 4 (v51 to v54) merged into `main`**, with OFF disabled by default, although it still costs power when on. | user |
| 2026-12-29 | **Nokia's TWL scripts may run on the phone** (v58, RAM boot). Reboot, watchdog reset and power-off were tested first, with OFF disabled. | user |
| 2026-12-29 | **Nokia's cpuidle table is not used** (v56 only): the `menu` governor then stays in C1 to C3 and CORE stays awake. The generic values stay. | Claude |
| 2026-12-30 | **v55 to v66 merged into `main`**, with OFF disabled by default, after v66 passed its checks in Debian. v66 is the new baseline, its kernel branch published and the default. | user |
| 2026-12-30 | **CORE OFF in suspend: design approved.** A sleep without a watchdog only as the last test step; of the keys only the power key wakes the phone. | user |
| 2026-12-30 | **Feeding the TWL5031's watchdog in suspend: design approved.** | user |
| 2026-12-30 | **No long sleep in a test without `suspend_max_sleeps`,** which wakes the phone after a set number of sleeps, after v76 lost the phone. | Claude, after the failure |

The milestone-1 design below was approved on 2026-12-16. Phase 0 is done, and Phase 1a (the mainline kernel and rescue initramfs) passed its hardware exit checks on 2026-12-16. MyDocs (eMMC p1) was omitted from the backup at the owner's direction.
