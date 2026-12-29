# n9-refresh: handoff

Last updated: 2026-12-29 ~14:45 CET (**The N9 has a temporary LXQt desktop, used by touch: the owner tried it and "it all works".** Branch `n9-lxqt` is merged into `main` with the owner's OK (local, not pushed); kernel v50 unchanged. `scripts/build-rootfs.sh desktop` has not been rerun since its last changes: run it once when the phone is off. It is off at boot: `systemctl start n9-desktop`. **Phone on, Debian on v50 over USB, desktop running**, modem off, no waiter. **Next: a small Harmattan trial on Qt 6**, not designed yet, see Next steps, "Phone UI".)
Earlier, 2026-12-29 ~13:50 CET (**Call sound is finished: all checks on v50 passed.** `n9-callsound` is merged into `main` with the owner's OK (local, not pushed). v50 is the new baseline; kernel branch `n9-v50`, 97 patches. **Phone on over USB with v50-rescue**, SIM in, modem off, no waiter. **Next: design a phone UI with the owner, see Next steps, "Phone UI".** Nothing is built or decided yet. See Next steps, "Modem, part 2".)
Earlier, 2026-12-29 ~12:10 CET (**Calls work both ways, also with headphones, on kernel v50. The branch is reviewed, the important findings are fixed. Left before the merge: one call on v50, one SMS and two tones with the owner, who will do them later, then their OK.** Nothing is being worked on. Branch `n9-callsound`, everything committed, not merged, nothing pushed; kernel branch `n9-v50`, 97 patches. Phone on over USB with v50, SIM in, modem off. The loader waiter belongs to the session: check with `pgrep -af wait-nolo`. See Next steps, "Modem, part 2".)
Earlier, 2026-12-24 ~15:35 CET (**Calls have sound both ways on kernel v49; the last open point of call 1 is whether the louder microphone sounds right.** v49 = v48 plus a fix for a crash at modem on. The owner was "really quiet" on the other phone, so `n9-callpipe` now adds 24 dB. A call with that at 15:28 is in the logs with a healthy level (voice peaks -11 to -21 dBFS), **but the owner has not said yet how it sounded: ask first (loud enough and clear? echo for the other side? hiss?).** Then calls 2 and 3. Branch `n9-callsound`, everything committed, not merged, nothing pushed; kernel branch `n9-v49`, 96 patches. **State at 15:31: phone on, Debian on v49 over USB, SIM in, 99 %, modem and oFono ON (left by `--keep`; `scripts/modem-test.sh off` ends that).** The loader waiter belonged to the old session: check with `pgrep -af wait-nolo`, and start it again before any modem test. See Next steps, "Modem, part 2".)
Earlier, 2026-12-24 ~12:10 CET (**The N9 has call sound: in the first incoming call the owner heard the caller clearly in the earpiece, the loudspeaker stayed silent.** Kernel v48 plus `n9-callaudio` and `n9-callpipe`. Tasks 1 to 5 of the [call sound plan](superpowers/plans/2026-12-24-n9-call-sound.md) are done, Task 6 (calls) has one call done. **Open: whether the caller hears the owner well enough, the microphone level was very low.** Branch `n9-callsound`, not merged, nothing pushed; kernel branch `n9-v48`, 95 patches. v47 stays the baseline until the plan is finished. **Phone left on, running v48 on USB, modem off, SIM in, no waiter** (the loader waiter was stopped). **Next: the three calls under Next steps, "Modem, part 2".**)
Earlier, 2026-12-24 ~11:18 CET (**Kernel v47 is the new baseline: DPLL3 can stop in CORE retention, 18.5-18.8 -> 16.0-16.2 mA (SIM in, modem off, unplugged, rescue), 2,287 stops, 139 checksums, 0 wrong. Off by default, the owner's decision;** a clean one-hour unplugged `power-log.sh soak 3600` was proposed before turning it on. Debian on v47: Wi-Fi and Bluetooth scan, speaker tones fine by ear. `n9-dpll3` merged into `main` (local, not pushed); kernel branch `n9-v47`, 92 patches, images `build/zImage-n9-v47` and `-v47-rescue`, NFS root keeps v46a's modules (same sources). Phone powered off, SIM in, no waiter. **Next: the owner picks: modem part 2 (call sound) or another feature.** See Next steps 0 (c).)
Earlier, 2026-12-24 ~10:55 CET (**The 20 mA idle lead is explained: it only appears without a SIM. Unplugged, dark, rescue, modem off: 19 mA with the SIM in, 35-36 mA with it out; modem on: 15-17 mA either way.** Which part draws it is not known. So all earlier idle figures around 35 mA were taken without a SIM. Phone powered off, SIM out, no waiter. **Next: the owner picks: DPLL3 workaround 2 (~4.5 mA), modem part 2 (call sound), or another feature.** See Next steps, "The phone draws less with the modem on".)
Earlier, 2026-12-24 ~10:25 CET (**Modem part 1 is finished (plan Tasks 1 to 5), except outgoing calls, and `n9-modem` is merged into `main` (local, not pushed).** v46a with the patched oFono is the new baseline. Sound, Wi-Fi and Bluetooth work with the modem registered. **The SIM is prepaid: send and dial nothing without asking the owner.** Phone running v46a, modem off, SIM in, no waiter. **Next: the owner picks: the 20 mA idle lead (modem off draws more than on), modem part 2 (call sound), or another feature.**)
Earlier, 2026-12-24 ~10:20 CET (**Task 4 of the modem plan is done except outgoing calls: with the owner's SIM the N9 registers on 2G, receives and sends SMS, answers a call and downloads over mobile data.** It needs a patched oFono (`scripts/build-ofono.sh`), installed in the NFS root. **The SIM is prepaid and one SMS cost 1 zł: send and dial nothing without asking the owner.** Phone running v46a, modem off, SIM in. **Next: Task 5, quick regressions with the modem registered.** See Next steps, "SIM tests".)
Earlier, 2026-12-23 ~21:30 CET (**Task 4, the SIM tests, is postponed to 2026-12-24 by the owner. Nothing about the SIM has been tested.** No phone work since 21:15. A waiter for v46a had been left running since 21:11, although this file said there was none; it loaded nothing and is now stopped. Resume at Next steps, "Next session", item 3.)
Earlier, 2026-12-23 ~21:15 CET (**Task 3 of the modem plan is done. With the modem on, the phone idles at 16 mA, against 36 with it off** (unplugged, dark, rescue), so switching the modem off probably makes something leak about 20 mA: the best lead yet on the parked idle hunt. **Next: Task 4, the SIM.** v46a-rescue failed once to bring up USB, cause unknown; see "Where it stopped".)
Earlier, 2026-12-23 ~21:00 CET (**The modem answers: oFono switches it on, identifies it and switches it off on kernel v46a.** No SIM tried yet. Branch `n9-modem` (project), `n9-v46a` (kernel, 90 patches), not merged. Image `build/zImage-n9-v46a`, modules `build/modules-v46a`, NFS root has v46's modules, which are the same sources. v45a stays the baseline until the modem work is finished. Phone powered off, no waiter. **Next session: unplugged current test, then the SIM; exact steps under Next steps, "Where it stopped".**)
Earlier, 2026-12-23 ~20:00 CET (**Headphone plug detection works on v45a**, the new baseline: image `build/zImage-n9-v45`, modules `build/modules-v45a` = NFS root, hashes in `build/feedback-v45{,a}/`. Kernel branch `n9-v45`, 85 patches. Project branch `n9-jack` is merged into `main` (local, not pushed). Phone powered off, no waiter. **Next: the owner picks the next feature, see Next steps.**)
Earlier, 2026-12-23 ~17:10 CET (**The light and proximity sensor works on v44**, the new baseline: image `build/zImage-n9-v44`, modules `build/modules-v44` = NFS root, hashes in `build/feedback-v44/`. Kernel branch `n9-v44`, 81 patches. All tasks of the sensor plan are done. Project branch `n9-v43` is merged into `main` (local, not pushed). Phone powered off, no waiter. **Next: the owner picks the next feature, see Next steps.**)
Earlier, 2026-12-23 (**v43 (mainline v7.4) passed its phone regression and is the new baseline**: image `build/zImage-n9-v43`, modules `build/modules-v43` = NFS root, hashes in `build/feedback-v43/`. **The light sensor's ID is 0x29, revision 0x01**, which mainline accepts. Task 1 of the sensor plan is done; Tasks 2-5 (host only) are next. Branch `n9-v43`, not merged or pushed. Phone powered off, no waiter.)
Earlier, 2026-12-23 (**Kernel rebased onto v7.4 (v43, not booted yet); light/proximity sensor designed and planned.** Branch `n9-v43` (project and kernel), not merged or pushed; all 71 patches apply unchanged. No new sensor driver is needed: mainline `tsl2772` covers the APDS-990x and gets extended. **v42a remains the tested baseline** (`build/zImage-n9-v42`, `build/modules-v42a`). The v43 build overwrites `build/zImage-n9{,-rescue}` and `build/modules`; the NFS root still has v42a's modules. Phone powered off, no waiter. **Next: the owner reviews the plan and picks how to run it, then Task 1, see Next steps.**)
Earlier, 2026-12-23 (**Vibration works, the notification LED and vibration work is complete on v42a**, the new baseline: image `build/zImage-n9-v42`, modules `build/modules-v42a` = NFS root. LED and speaker regression passed. **Next: the owner picks the next feature, see Next steps.** Project branch `n9-feedback` is merged into `main` (local, not pushed), kernel branch `n9-v42`. Phone powered off, no waiter. Close any VirtualBox VM with a Nokia USB filter before a NOLO boot.)
Earlier, 2026-12-23 (**v41e passed its phone retest and is the retained baseline.** Kernel `n9-v41e`, LOCAL 0066, use it for v42. The slow flash is accepted, cause unknown, do not chase it. Vibration Task 3 continues as below. Phone powered off, no waiter. Before any NOLO boot check that no VirtualBox VM has a Nokia USB filter, see "NOLO transfer failures".)
Earlier, 2026-12-22 (**Vibration Task 3 in progress.** [Transport evidence and capture format](research/2026-12-22-n9-vibra.md). Remain on v41c until waveform and timing are established. Stock Harmattan confirmed the vibrator device but refused debugger attachment. No captured waveform. No v42 build or test boot. Owner confirmed the phone is powered off.)
Earlier, 2026-12-22 (**v41c is the retained baseline.** The fast heartbeat is off at boot, the charging light is preserved by owner request, and the separate slow flash remains unresolved. v41d was a diagnostic only. Phone powered off, no waiter. For v42 use kernel `n9-v41c`, LOCAL 0066. See Next steps.)
Earlier, 2026-12-22 (**v41b LED hardware retest passed.** Owner confirmed all stages before and after reload. The usual two-second blink continues during every pattern and remains unexplained. Phone powered off, no waiter. Use `n9-v41b` as the v42 base, LOCAL 0065. Next planned work is vibration signal research.)
Earlier, 2026-12-22 (**LED review fixes built and installed on the host for v41b. Hardware retest pending.** Project `n9-feedback`, kernel `n9-v41b`. No phone boot or waiter. Next, repeat Task 2 with the owner before vibration. v41a remains the hardware-tested rollback.)
Earlier, 2026-12-22 (**Notification LED Tasks 1–2 pass on v41a.** Branch `n9-feedback`, kernel `n9-v41a`, phone powered off, no boot waiter. The owner confirmed steady brightness, timer blink and breathing. A separate slow blink persists even with LP5521 unloaded. See Next steps. Next: Task 3, vibration signal research.)
Earlier, 2026-12-22 (**Notification LED and vibration selected. Design approved, implementation plan written.** On main, v40 remains the last tested kernel. Documentation only, no hardware touched, last recorded state powered off with no waiter. **Next: review the plan, choose execution method, then Task 1, LP5521 on v41.** See Next steps below.)
Earlier, 2026-12-21 ~22:05 CET (**Audio is done: Task 7 passes on v40.** Touch: every complete tap within 28 px of its marker, both swipes end to end. Wi-Fi: associated in 3 s, DHCP, 19/20 pings, 24.3 Mbit/s up, 25.6 down. Bluetooth handoff: the music moved to the ULT FIELD 3 when it connected (sink pinned at 15 %) and back to the phone's speaker when it was switched off; the owner heard it clean. It was on the speaker for ~21 s, not the planned minute. No audio, UART or DMA errors in dmesg. Patch 0051's message now carries the amplifier test. Phone powered off, no waiter. Branch `n9-audio`, **merged into `main`** the same evening, nothing pushed. **Next: the owner picks the next area.** Logs `build/hw/touch-20261221-215551/`, `wifi-20261221-215941/`, `audio-v40-handoff/`.)
Earlier, 2026-12-21 ~21:50 CET (**v40 boots; audio Task 7 Steps 0, 3 and 4 pass.** Quiet tones on speaker and headphones fine by ear. **The headphone amplifier problem is real and 0051 fixes it**: with the amplifier on, a sysrq reboot into v40-rescue left register 0x01 at 0xc0 (still on, marker volume kept); loading the v40 driver set it to 0x01 (off, muted). A forced reboot during playback also left it off (0x01) with no driver loaded, so the shutdown handler works. `audio-rescue-load.sh` ran on v40-rescue: both cards, speaker amplifier low. Idle current without the audio modules: 36.7 / 36.0 mA, CORE retention 97 / 92 %. With them loaded (same boot, nothing played): 36.5 / 36.2 mA, 97 / 97 %, so no measurable cost. The default sink saved in Task 6 is cleared. **Stopped for a new session at the owner's request; phone powered off, no waiter, all committed on `n9-audio`, nothing pushed. Remaining, none of them started: touch, Wi-Fi, Bluetooth handoff on v40 Debian** ("Next session" under Next steps 00), then the owner decides on merging. Logs `build/hw/audio-v40-probe/`, `build/hw/power-20261221-214443/`, `-214747/`.)
Earlier, 2026-12-21 ~21:33 CET (**Audio review fixes: v40 built, not booted** (nor was v39, an intermediate step). Branch `n9-audio`, kernel branch `n9-v40`, 58 patches. Two source changes from v38: suspend ops in `nokia-n9.c` (now 0056), and new 0051, `tpa6130a2` mutes the headphone amplifier and sets its shutdown bit at probe and at reboot/power-off. The amplifier hangs directly on the battery and the driver never wrote those registers, so it could stay on after a crash, reboot or power-off during headphone playback (from the source, not measured). The HiFi format patch now comes before the N9 speaker DT (0048/0049 swapped) and names the mainline regression in `Fixes:`. `audio-rescue-load.sh` no longer needs busybox `mountpoint`. v40 modules are in `/srv/n9-rootfs`; v38's are kept in `build/modules-v38` (same release name `7.4.0-rc7-n9+`, so the scripts cannot tell the versions apart). Review of all audio commits since `fc089e2`: every patch belongs in the stack (0046, 0052, 0053 and 0055 are bindings only, not needed to run). Commits `e3b4850`, `59fa4f8`, `1ad6f0b`; nothing pushed or merged. Phone not touched in this session, still powered off; no waiter. **Next: Task 7 on v40, starting with a short speaker and headphone check, then the amplifier test (plan, Task 7 Step 0).**)
Earlier, 2026-12-21 ~21:15 CET (**Audio Task 6 done on v38; Task 7 partly done; stopped for a new session.** Branch `n9-audio`, kernel branch `n9-v38`. Task 6 Steps 3–7 passed on v38: left/right correct and no loud pop (only a faint, acceptable end transient); **HP_VOL=21 approved at full scale** (−20 → −14 → −8 → −2 dBFS, then the first 0 dBFS tone off the ears and 0 dBFS on the ears); `n9-dac33` UCM added and installed (`Headphones`, `PlaybackPriority 100`, DAC digital 127/switch on, TPA6140A2 21, no volume element). `wpctl status` lists Speaker (default) and Headphones; switching the default both ways moves the music, the speaker amplifier stays low for Headphones, and unbinding/rebinding `sound-dac33` leaves Speaker working and restores the card plus headphone playback. Committed `audio: headphones (v38), chosen by hand` (`0bfd2ce`). **Note:** Debian trixie's WirePlumber 0.5.8 `wpctl set-default` is broken on armhf (`Node '<id>' not found`; upstream #773, fixed in 0.5.9); switching was validated through `pw-metadata -n default 0 default.configured.audio.sink '{"name":"<node.name>"}'`. Task 7: battery check passed on v38 Debian (charging, 1000 mA, 4.191 V, 100 %); `scripts/audio-rescue-load.sh` written but not yet run on rescue; touch/Wi-Fi/Bluetooth regressions and idle current not yet run (owner deferred). Logs `build/hw/audio-20261221-201824/`. Phone powered off; no waiter. **Next: Task 7 Steps 1–2 (touch taps/swipes, Wi-Fi association + ping, Bluetooth speaker handoff), Step 3 run `scripts/audio-rescue-load.sh` on v38-rescue, Step 4 idle current (`power-log.sh ret`, load modules, `ret` again), final HANDOFF and commit, then owner decides merge.**
Earlier, 2026-12-21 ~19:03 CET (**v38 boots and raw wired headphones work; stopping at the owner's request.** Branch `n9-audio`, kernel branch `n9-v38`. Both ALSA cards registered (DAC33 card 0, TWL5031 card 1); I2C 1-0019 and 1-0060 bound. The TPA6140A2 reports revision 3 (`UNTESTED version detected (3)`), exactly as the reference kernel did on this phone (`build/hw/idle-6.18.55-n9-reference-ga036c7b31b72-20261220-164746/log.txt`). Its correct 0–21 volume control is exposed. DAC digital gain 127, switch on; −20 dBFS tones at amp steps 2, 4, 6, 8, 10, 12, 14, 16, 18, 20 and 21 all heard clean and comfortable by the owner. Speaker amplifier remained low throughout headphone playback; no new audio/DMA warnings. Logs `build/hw/audio-v38-probe/`, `build/hw/audio-20261221-185808/`. **HP_VOL has not yet been approved at full scale. Next: Task 6 Step 3 (left/right and pops), Step 4 (gradual full-scale confirmation), Steps 5–7 (UCM and independence), then Task 7.** Phone powered off; no waiter. Both v38 images and matching modules remain installed.)
Earlier, 2026-12-21 ~18:56 CET (**Audio Task 5: v38 built, awaiting hardware.** Branch `n9-audio`, kernel branch `n9-v38`. Patches 0050–0056 implement the TPA6140A2 match and supply binding, DAC33 binding and OF match, N9 headphone machine driver and DT. LOCAL is now 0057. Debian and rescue images `build/zImage-n9-v38{,-rescue}` built; fragment check and three binding examples passed, v37/v38 DT schema diagnostics identical. Installed 818 matching modules in `/srv/n9-rootfs`. Phone powered off. **Next: Task 6, headphone session.**)
Earlier, 2026-12-21 ~18:49 CET (**Audio Task 4 passes on v37a.** Branch `n9-audio`.
UCM HiFi exposes Speaker and Mic, WirePlumber speaker priority 900. Quiet tone and 9.64 s recording passed by ear (mic peaks -22.1/-22.5 dBFS), and 60 s music was clean with zero `pw-top` errors. Full-scale 1 s tones at 100% and 150% were both accepted; `amixer contents` was unchanged. The amplifier was low/high/low across playback and returned low after reboot during playback (NOLO successfully caught and RAM-booted v37a; no lasting noise). Corrected `audio-test.sh` cleanup so PipeWire mode leaves UCM speaker routes under WirePlumber control. Logs `build/hw/audio-20261221-184138/`. Phone powered off, no waiter. **Next: Task 5, kernel v38 headphones.**)
Earlier, 2026-12-20 23:05 CET (**Stopping for tomorrow; raw audio passes, PipeWire setup installed but untested.** Branch `n9-audio`.
Kernel v37a (`build/zImage-n9-v37a`, `-v37a-rescue`) is built, matching modules installed in `/srv/n9-rootfs`.
ALSA UCM `n9-twl5031` (Speaker, Mic) sets the approved SPK_FINE=63 and MIC_GAIN=6, and the WirePlumber output priorities are installed from the overlay. Both UCM files pass ALSA config syntax parsing, the WirePlumber rule parses with `pw-config`, and live root files match the overlay.
**Next tomorrow: Task 4 Step 3 (boot v37a, validate UCM and PipeWire), then Steps 4–7, then headphones (v38).** Phone powered off, USB gadget gone, no waiter running. The idle hunt stays parked.)
Earlier, 2026-12-20 ~23:03 CET (**Audio Task 3 passes on v37 with the corrected module.** Initial boot failed card registration (`-EINVAL` from TWL4030 set_fmt): ASoC chose I2S without a clock provider. Patch 0049 sets the initial codec-clocked HiFi format; LOCAL is now 0050. Both playback and capture registered after hot-loading the fixed module. Kernel v37a and its rescue image built, corrected modules installed in the Debian NFS root after poweroff. They have not been RAM-booted yet.
Quiet tones through fine 63 and full-scale tones through fine 63 passed by ear. **SPK_FINE=63**, approved again on repeat. Slight stop transient was acceptable to the owner. One minute of the owner's music at fine 51 with additional 12 dB source attenuation was clear and comfortable; no underruns or new DMA errors. TWL GPIO 7 went low/high/low throughout. Microphones: gain 10 gave clear quiet speech (peaks -5.9/-15.5 dBFS), but clipped 288 left samples during louder duplex speech. **MIC_GAIN=6** (-4 dB relative to the first test), final simultaneous 10 s recording peaks -10.1/-18.0 dBFS, 0 clipped samples, no xruns, clear by ear. Logs `build/hw/audio-v37-probe/`, `build/hw/audio-20261220-223924/`, `-225733/`, `-225910/`. Phone powered off. **Next: Task 4, UCM and PipeWire** on `n9-audio`.)
Earlier, 2026-12-20 ~22:35 CET (**Audio Tasks 1–2: kernel v37 built, not booted.** Patches 0046–0048 add
auxiliary devices to `omap-twl4030` and the N9 speaker amplifier and microphones; LOCAL is now 0049. Both
`build/zImage-n9-v37` and `-v37-rescue` built, DT binding check passed, v36/v37 schema diagnostics identical.
The v37 modules and `alsa-utils`/`alsa-ucm-conf` are installed in the Debian NFS root.
`scripts/audio-test.sh` and `scripts/audio_tool.py` are ready for the first hardware session.
Branch `n9-audio`, phone still off. **Next: audio Task 3, raw ALSA speaker and microphone session with the owner.**)
Earlier, 2026-12-20 ~17:10 CET (**Idle hunt parked: 35-36 mA dark on v36, cause not found.** Stock held at retention draws 8.0 mA, with OFF
3.2 mA, so OFF mode is worth only ~5 mA and ~27 mA is waste in our retention state (~4.5 of it DPLL3). The retention voltage does drop and the SoC's core
supplies answer by a few mA only, so most of the waste is probably outside VDD1/VDD2. Ruled-out list and open ideas: Next steps 0, "Parked".
Branch `n9-idle-chips`, merged into `main`. Phone powered off from v36-rescue. **Next: audio** (owner's choice, Next steps 00): designed, next the plan.)
Earlier, ~12:20 CET (**Stock Harmattan idles at 3 mA on this phone (same gauge), against our 35-36 mA on v36. So the
~32 mA gap is real and ours. Stock is in C7 with MPU and CORE OFF 98 % of the time; we stop at retention and have no TWL sleep scripts.**
`scripts/stock-power.sh`, `build/hw/stock-power-20261220-121803/`. Branch `n9-idle-chips`, not merged; script and this update not committed.
Next: the TWL's sleep settings, then OFF mode (Next steps 0). Phone left in Harmattan on USB.)
Earlier, ~12:00 CET (**Idle hunt, v36-rescue: Bluetooth, GPS, NFC, DAC33, FM, LED, vibra, TV-out, SGX, CAM and the eMMC
are ruled out (~1 mA at most each). DPLL3, kept locked by patch 0043, costs ~4.5 mA (35 -> 30.5 mA with it stopping); ~30 mA unexplained.**
Next was: stock Harmattan's idle current on the same gauge (done, above).)
Earlier, ~11:30 CET (**Idle current explained in part: the panel was lit in the earlier run (~49 mA) and the
modem was on (~15 mA). Kernel v36 = v35 + patch 0045 (modem held off) idles at 35-36 mA, ~150 mW, dark.** v36-rescue booted; the Debian image
has not. Branch `n9-panel-power`, merged into `main`. Phone powered off. Next: the remaining ~36 mA (Next steps 0).)
Earlier, 2026-12-20 ~11:10 CET (**CORE retention saves no measurable power: 82.6 mA with and without it**
(v35-rescue, cable out, `build/hw/power-20261220-110610/`, new `scripts/power-log.sh`). Something outside CORE draws
~80 mA. Phone powered off. Next: find it; OFF mode is not worth it before that (Next steps 0).)
Earlier, ~10:50 CET (**CORE and PER retention work on kernel v35** = v34 + patches 0041-0044 (watchdog
force idle, temperature sensor clock only for conversions, DPLL3 kept locked, UART1/4 and USB host off; LOCAL now 0045);
`build/hw/coreret-20261220-103623/`, `build/hw/pmstress-20261220-104043/`, branch `n9-core-retention`, merged into
`main`. Phone powered off. Next: power figures, then the owner's choice (Next steps 0).**
Earlier, 2026-12-19 ~23:55 CET (**Kernel v34: CPU voltage fixed, cpuidle reaches C3** = v33 + patch 0040 (VDD1
through the voltage controller; LOCAL now 0041), `omap3_isp` out of the config; `build/hw/pmstress-20261219-234758/`,
`build/hw/pm-20261219-234915/`, branch `n9-cpuidle`, merged into `main`. Phone powered off. Next: CORE and PER retention (Next steps 0).**
Earlier, ~23:20 CET (**Magnetometer passes on kernel v33** = v32 + DT patch 0039 (supplies, mount
matrix; LOCAL now 0040), `build/hw/mag-20261219-230733/`, `n9-magnetometer` merged into `main`. Phone powered
off.** Earlier, ~23:05 CET (**Keys pass on v32 (first boot of `zImage-n9-v32`), no kernel work
needed** (`build/hw/keys-20261219-225541/`, branch `n9-keys`, merged into `main`). Phone powered off with its own power key.
Next: the magnetometer (Next steps 0).** Earlier, ~16:40 CET (**Wi-Fi session 5 (`build/hw/wifi-20261219-162521/`): the
first-auth no-ack is FIXED, Wi-Fi passes everything. Kernel v32** = v31 + patch 0038 (throwaway device
role before the first join after a firmware boot; LOCAL now 0039). `n9-wifi` reviewed and merged into
`main`. Phone powered off. Next: the keys (Next steps 0).** Earlier, ~16:20 CET (**Wi-Fi session 4 (v30, `build/hw/wifi-20261219-160139/`, hotspot on ch 10): the slow download is SOLVED: BlueZ's LE background scan (30 of every 60 ms, kernel default, runs while a bonded LE device waits to auto-connect) starves Wi-Fi receive: 1.2 -> 24-26 Mbit/s with the scan at 11.25/1280 ms (`main.conf`, no kernel change). First-auth no-ack: not TX power, not coex; it is the first STA session after a firmware boot. Bluetooth KEY_POWER rule replaced: the old one never worked. **Phone powered off.** Next: Next steps 1a/4a, item 3.** Earlier, ~14:45 (**Wi-Fi off the phone, Next steps 1a/4a step 1 done: Harmattan also asked for 20 dBm (`wlan_tx_power` default 8 -> `wlancond` 2000 mBm), and the NVS caps the chip at ~14.5-19 dBm anyway, so the TX power lead for the first-auth no-ack is weaker; `wl1271-cal`'s band-edge clamp applies only to US-style regions or no SIM, so the CAL NVS we use is what stock pushed. Next: step 2, a short session (still worth one pass). Phone off.** Earlier, ~14:10 (**Wi-Fi session 3 (v30, `build/hw/wifi-20261219-134323/`, hotspot now on ch 1): the slow download did not come back (8.0 Mbit/s down, 5.3 up, `rxdiag` base 9.5-10.2), but loss comes in bursts (a few minutes of 30-65 % phone ping loss while the PC had 0 %). `rxdiag`: **Bluetooth coexistence off doubles download (17.6 Mbit/s), BT rfkill-blocked 13.8**; no-STBC/no-A-MPDU/no-HT no better. First-auth no-ack: **not ROC** (ROC completes before the auth); each auth frame is sent 10x at 1 Mbit/s, no ack. The failed first auth runs at `dot11_cur_tx_pwr 20` (or the firmware's boot default), the working second one at 0 dBm, pushed by a wlcore bug; explicit low power right after a firmware boot is untested. Next: Next steps 1a, new ordered list. **Phone powered off**, catcher stopped.** Earlier (entry stamped ~14:30, written before this session; the stamp was off): (**Wi-Fi off-phone investigation done (Next steps 1a, steps 1-3): the slow download is steady downlink loss, most likely after the chip ACKs (MCS 7 holds while TCP loses ~15-20 % of full-size frames); the 2.1 s RTT was a one-off ARP wait at the start of the ping. Ranked hypotheses: RX aggregation, chip RX overruns/decrypt, RX STBC, BT coex; first-auth no-ack: the auth goes out before the firmware's remain-on-channel completes (`wl12xx` never waits for it). No kernel build needed: new `scripts/wifi-test.sh` stages `rxdiag` and `authdbg` settle them on v30. Next: a short diagnostic session with the owner (Next steps 1a, step 4).** Earlier, ~13:35: **Wi-Fi session 2 (v30, `build/hw/wifi-20261219-131436/`, host on the same hotspot): Wi-Fi works but receive is poor, cause on the phone side.** Side by side 60 pings to the hotspot: host 0 % loss (max 15 ms), phone 3.3 % with RTT up to 2.1 s; iperf3 up 11.7 Mbit/s, **down 0.84-1.15 Mbit/s** with power save on or off (Harmattan did ~8 Mbit/s on this phone; SDIO 25 MHz 4-bit, CPU not saturated, IRQ GPIO level-high fires); **the first auth after every link-up/reload is not acked** (3 tries in 30-50 ms), then wpa_supplicant waits 60-80 s, so both stress reloads missed 30 s; idle 185 mA associated vs 169 mA off. Next: off-phone investigation of the slow receive and the first-auth no-ack, Next steps 1a (ordered list). **Phone powered off**, catcher stopped. Earlier, ~13:15: **Wi-Fi works: hardware session on kernel v30 passed** (results `build/hw/wifi-20261219-125225/`): WL1271 PG 3.1 with its own fuse MAC `64:7b:d4:ef:de:01` (no `--mac` fix needed), firmware Rev 6.3.10.0.142 with this phone's NVS, WPA2-PSK to the owner's phone hotspot on 2.4 GHz ch 6 (-49 dBm, up to 65 Mbit/s MCS 7), DHCP, 4/4 re-associations (link down/up, module reload) in 7-15 s, idle 161 mA associated vs 168 mA with Wi-Fi unloaded (Wi-Fi idle cost within noise). Open: ~7-10 % ping loss to the hotspot (same with power save off, 0 TX failures), a first connect after boot that made no attempt in 30 s. WPA3/SAE is impossible on wl12xx (no AES-CMAC, so no PMF); the NVS has `dual_mode_select = 1`, 5 GHz BSSes are seen in scans (802.11a only), connect untested. Three script bugs fixed (commit 5bf59f4), fixes not yet run on the phone. **Phone powered off**, catcher stopped. Next: Next steps 1a. Earlier, ~13:30: **Wi-Fi Tasks 1-3 built on branch `n9-wifi`, not yet booted: next is the hardware session (Next steps 1a, "Next session").** Kernel **v30** (`build/zImage-n9-v30`, `-v30-rescue`) = v29 + patch 0035 `ARM: dts: ti: omap3-n9: Add the Wi-Fi` (LOCAL now 0036); wlcore modules in `/srv/n9-rootfs`; this phone's NVS (`scripts/wifi-nvs.py` from the CAL backup -> `build/wifi/wl127x-nvs.bin` -> `usr/lib/firmware/updates/ti-connectivity/`); `firmware-ti-connectivity` (Rev 6.3.10.0.142), `iw`, `wpasupplicant`, `iperf3` in the NFS root (`scripts/build-rootfs.sh packages`); session script `scripts/wifi-test.sh`. **Phone powered off.** Earlier, ~13:00: **Wi-Fi started: design and plan written, nothing built yet.** Mainline `wlcore`/`wl12xx` (not Nokia's old driver), linux-firmware's `wl127x-fw-5-sr.bin` (Rev 6.3.10.0.142, TI's last; the driver needs >= 6.3.10.x.133, so stock's 6.1.1.39.339 is out), this phone's own NVS from the CAL backup. Design `docs/superpowers/specs/2026-12-19-n9-wifi-design.md`, plan `docs/superpowers/plans/2026-12-19-n9-wifi.md` (4 tasks: DT patch 0035 -> kernel v30, NVS extractor + rootfs packages, `scripts/wifi-test.sh` + one hardware session, HANDOFF/merge); awaiting the owner's review of the plan and the execution method (recommended: native/inline). Next steps 1a. Earlier, ~12:20: **Touchscreen works on factory settings: kernel v29**, branch `n9-touchscreen` merged into `main`. Patch 0034 `ARM: dts: ti: omap3-n9: Add the touchscreen` (LOCAL now 0035): the chip's own NVM settings report X along the long side, so the node has `touchscreen-swapped-x-y` + `touchscreen-inverted-y`. Two sessions with `scripts/touch-test.sh`: on v29 taps land within 1-23 px of the markers, swipes Y 4..849, idle IRQ quiet, GPIO 61 pad already mode 4 input pull-up (NOLO; no pinctrl needed). Open: the first square of each session got no touch (IRQs but no events), most likely the test's own artefact (every evtest open recalibrates the chip; a finger during calibration becomes baseline, factory T8 has anti-touch recal off), not proven. **Phone powered off**, catcher stopped. Next: Wi-Fi (Next steps 1b). Earlier, ~12:30: **Touchscreen started, before Wi-Fi (owner's call): design and plan written, nothing built yet.** Factory settings first (the chip's own NVM configuration, nothing written to the chip); Nokia's ES40 settings into RAM only recorded for later. Design `docs/superpowers/specs/2026-12-19-n9-touchscreen-design.md`, plan `docs/superpowers/plans/2026-12-19-n9-touchscreen.md` (4 tasks: DT patch -> kernel v28, `scripts/touch-test.sh`, one hardware session, HANDOFF); awaiting the owner's review of the plan and the execution method. Next steps 1. Earlier, ~11:45: **Session 9 finished: Test 4, a wedge during A2DP, passes**: one reset ~5 s after the wedge, the speaker reconnects by itself, all 5 plays rc=0, the owner heard clean audio. Two notes: one `Frame reassembly failed` at the reset (most likely our own queued ACL echoed by the LOOP wedge after `nokia_close()` turns flow control off, not a stale chip frame), and **the chip sent a Hardware Error 0x23 itself** right after the reload (first ever; recovered by a second reload in 0.55 s). 0023/0029 "Tested on" and the cover letter updated, series rebuilt, check ok. **Phone powered off**, catcher stopped. **`n9-bluetooth` merged into `main`** (fast-forward), Stage 2 ledger and the upstream worktree removed. Next: Wi-Fi (Next steps 1); **upstreaming deferred by the owner until everything on the N9 works** (pre-send checklist in Next steps 1). Earlier, ~11:35: **Stage 2 hardware session 9 on v27-dbg: the review fixes pass on the phone** except the one test left (a wedge during A2DP, needs the speaker): idle wedge recovers with no `Frame reassembly failed`, down/up and 5 timeout races leave nothing stuck, rfkill/power x3, OBEX 3 x 5 MB sha256 ok, `ti1273.bin` fallback works. **Phone left running on v27-dbg, catcher armed** (Next steps 1 has the exact steps). Earlier, ~12:30: **Whole-branch review done; its fixes are kernel v27, not booted**: the recovery flag can no longer stay set (device not up / user channel), a stale RX frame is dropped before the recovery setup, `ti1273.bin` fallback when a version-specific file is missing, no silence check with a user channel; upstream series regenerated. Next: one short hardware check of v27-dbg (Next steps 1). Earlier, ~11:15: **Bluetooth Stage 2 done (off the phone)**: Task 5 ruled (every "seen" row has a tested patch), Task 6: SCO can go over HCI (TI 0xFE10; the N9 firmware never sends it), the upstream series is in `kernel/upstream/bluetooth/` (cover + 10) and `kernel/upstream/serial/` (1), checkpatch only Signed-off-by, `git am` clean on v7.4-rc7, **nothing sent**; 0032's message reworded (no code change). Next: the whole-branch review, then merge, then Wi-Fi (Next steps 1). Earlier, 2026-12-18 ~23:50: **Stage 2 hardware session 8 on v26-dbg: no crash in 56 OBEX pushes** (60 on v26 with session 7; v25 had 2 in ~39), UART2 never runtime-suspends while open; the crash looks tied to the pre-fix RX path, cause not understood. Earlier, ~23:20: **Off the phone: the crash record decoded**: L3 status bit 19 only, error log MULTI + in-band from SDMA_RD_4; the "address 0" is most likely not a real address; UART2 should not runtime-suspend while open (code reading); the v26-dbg channel dump decides, see Next steps 1. Earlier, ~22:55: **Stage 2 hardware session 7 on v26-dbg: the RX fix works** (0 line errors in 4 loaded pushes, RTS 10-14 changes per push instead of ~14 600; A2DP, clicker, wedge recovery pass; "Tested on" in 0032/0033); the phone powered itself off once: a Bluetooth input device sent KEY_POWER, fixed with a udev rule; next: the crash hunt off the phone, then the rest of Stage 2 (Next steps 1). Earlier, ~22:25: **Off the phone: kernel v26 built with the RX fix** (0032 no RTS drop while host-wakeup is high, 0033 100 ms autosuspend) **and `zImage-n9-v26-dbg`** (+ an SDMA dump before the L3 `BUG_ON`), not booted; next: hardware session 7 (Next steps 1). Earlier, ~22:45: **Stage 2 hardware session 6: the RX line errors are the runtime-suspend race (all 6 traced), and the OBEX crash was caught** (SDMA read error at address 0 -> L3 timeout `BUG_ON`); next: the RX fix as kernel v26 and the crash hunt. Earlier, ~22:05 off the phone: hypothesis (every RTS change sits inside an LCR 0xbf window). Earlier, ~22:10: **Stage 2 hardware session 5: the UART line errors come from runtime PM**: 16 x 5 MB pushes, `power/control` `on` 0 errors in 8, `auto` 7 in 8, two of them reached the stack (bogus ACL handle, H4 reassembly failures); next: find what 0027's RTS toggle does to RX and fix it (Next steps 1). Earlier, ~22:00: **Off the phone: the UART fe/pe/brk counts are real RX data loss, hidden by L2CAP ERTM retransmission** (9 of 10 error ticks line up with an SREJ; baud exact on both ends; not LE events); next is a hardware test, PM held on vs auto (Next steps 1). Earlier, ~21:50: **Stage 2 hardware session 4 done (v25-nodma, v25-dbg): the OBEX crash did not come back** in 9 pushes on the debug kernel (lockup/hung-task detectors, panic on oops: silent), 16 clean since the crash; v25-nodma A2DP clean by ear; 0031 has its "Tested on" paragraph. A2DP stutters while a 5 MB OBEX push runs at the same time: CPU 0 % idle with the test harness, the owner accepts it as the hardware's limit. Next: Next steps 1. Earlier, ~21:15: **Off the phone: debug image `build/zImage-n9-v25-dbg` built for the crash hunt** (lockup/hung-task/workqueue detectors, panic on oops; modules beside v25's), see Next steps 1. Earlier, ~21:05: **Stage 2 hardware session 3 on v25 done, to be repeated in part.** 0031 works: **a wedge during A2DP is now detected and reset in ~5 s** (Review Focus 4 passes), never a false ping in normal use. UART fe/pe: counted with DMA **and without DMA** (so not DMA error attribution), seen only with an LE link up, payload always intact, no `oe`. **New: one kernel crash (panic -> reboot after 10 s) during a 5 MB OBEX push host->phone**, not reproduced in 7 more pushes; its log was lost (the phone went on into Harmattan). The owner was away for the no-DMA A2DP listening test. Next: hardware session 4 (Next steps 1). Earlier, ~19:55: **Stage 2 Task 5 started: the owner ruled "do both".** (a) kernel **v25** = v24 + patch **0031** `Bluetooth: hci_nokia: Check a silent controller with a command` (sent something, nothing back for 3 s -> HCI Read Local Version; a stuck chip lets it time out and 0029 recovers; LOCAL = 0032); 0030 has its "Tested on" paragraph. (b) experiment image `build/zImage-n9-v25-nodma` (UART2 without DMA, not committed) to tell whether the fe/pe counts come from the DMA receive path. Built, **not booted**. Next: hardware session 3 (Next steps 1). Earlier, ~19:30: **Stage 2 Task 4 done: hardware session 2 on v24.** Finding 1 fix (0030) confirmed: the race happened on its own with the Keychron and it bonded; the BLE clicker bonds, works, reconnects; stress: inquiry 95/100, power 12/12, OBEX 20 MB both ways sha256 ok, A2DP 10 min clean; **a natural wedge happened and 0029 recovered it unattended**; two new items for the owner: **a wedge during pure A2DP is never detected** (0029 triggers only on a command timeout; Review Focus 4 fails) and **UART fe/pe counts under sustained RX** (payload intact). Next: the owner rules on those, then Task 5 (Next steps 1). Earlier, ~18:40: **Stage 2 Task 3 done: Finding 1 is a kernel bug, fixed in kernel v24** (patch 0030 `Bluetooth: MGMT: Pair an LE link only once L2CAP is set up`, LOCAL = 0031; built, not booted). Next: Task 4, hardware session 2 on v24 (Next steps 1). Earlier, ~17:55: **Stage 2 Task 2 done: hardware session 1 on v22**: automatic wedge recovery works (3/3, ~3 s, bonded keyboard reconnects); a chip held dead gets one attempt; unloading while wedged took 30 s, so 0028 was fixed (flow control off in `nokia_close()`: now 0.8 s) -> **kernel v23**; no natural wedge in 10 cycles; Finding 1 reproduced once and captured, depends on timing. Next: Task 3, Finding 1 off the phone (Next steps 1). Earlier, ~17:17: kernel v22 built (Stage 2 Task 1). Earlier the same afternoon: **Bluetooth Stage 1 done** (plan Task 6): summary under Current state, Stage 2 planned in `docs/superpowers/plans/2026-12-18-n9-bluetooth-stage2.md`, awaiting the owner's review (Next steps 1). Earlier, ~16:35: **Bluetooth Task 5 session B done** on v21 with the owner's devices: classic HID keyboard, LE HID keyboard (HoG), A2DP to a speaker (clean by ear) and HFP signalling pass, 0 UART/HCI errors, no wedge; MOMENTUM 4 headphones refused pairing (their side); next is Task 6 (Next steps 1). Earlier on 2026-12-18 ~14:45: **v21 booted, Bluetooth Task 5 session A finished** on the host peer: GATT read, OBEX phone->host and PAN pass; HoG not done (harness, not the chip); no wedge, 0 UART/HCI errors; next is session B with the owner's devices (Next steps 1). Earlier on 2026-12-18: v21 built: patch 0028 bounds `hci_nokia`'s wait for the UART to drain, so a re-probe recovers a wedged chip. Before that, 2026-12-17 ~23:50: **Bluetooth Task 5 session A, partly done** on v20: lasting bond, RFCOMM, OBEX host->phone pass; the chip **wedged twice** and a stuck unload exposed an `hci_nokia` hang (fixed in v21). Before that (~23:10): **v20 booted, the Bluetooth RX fix works**: clean inquiry with runtime PM `auto`; 0027 is the cure. Before that: Task 4 got the adapter up (v19); battery plan done, **the N9 charges on our kernel** (v17)). Read this first, then `docs/research/2026-12-16-n9-mainline-debian-research.md`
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

The milestone-1 design below was approved on 2026-12-16. Phase 0 is done, and Phase 1a (the mainline kernel and rescue initramfs) passed its hardware exit checks on 2026-12-16. MyDocs (eMMC p1) was omitted from the backup at the owner's direction.

## Current state

**At a glance (2026-12-23).** Baseline: **v45a** = image `build/zImage-n9-v45{,-rescue}` + modules `build/modules-v45a`
(already in the NFS root), mainline v7.4 + 85 patches, kernel branch `n9-v45`, everything merged into `main` (local, not
pushed). Working: display, touch, keys, charging, Wi-Fi, Bluetooth, speaker, microphones, headphones with plug detection,
notification LED, vibration, magnetometer, light and proximity sensor. A Bluetooth speaker takes over and
hands back. **Bluetooth Stage 2 is done** (summary below); its upstream series waits in
`kernel/upstream/` for the owner's `Signed-off-by`. Open from Bluetooth: the OBEX-push kernel crash
(2 in ~39 on v25, 0 in 60 on v26). Debian 13 armhf on an NFS root over USB ECM
(`root@192.168.2.15`).

| Works on hardware | Since |
|---|---|
| Modem on, identified and off through oFono, no SIM; off costs no extra current (branch `n9-modem`, not the baseline yet) | v46a, 2026-12-23 (`build/hw/v46a`, `modem-20261223-*`) |
| Headphone plug detection: sound follows the plug both ways, also mid-song and if plugged in at boot; Bluetooth keeps priority | v45a, 2026-12-23 (`build/hw/v45a`, `jack-20261223-*`) |
| White notification LED `white:status`: brightness, timer trigger, LP5521 engine breathing, clean stop, module reload | v41, final v41e 2026-12-23 (`build/hw/led-v41e`) |
| R&D sleep indicators (GPIO 92) off at boot, `debug::sleep` still usable by hand | v41c, 2026-12-22 (`build/hw/led-v41c`) |
| Audio regressions: touch, Wi-Fi (24/25 Mbit/s), battery charging, idle current unchanged by the audio modules | v40, 2026-12-21 |
| PipeWire hands playback to a Bluetooth speaker when it connects and back when it goes | v40, 2026-12-21 (`build/hw/audio-v40-handoff`) |
| Raw ALSA wired headphone playback through capped gain 21; HP_VOL=21 approved at full scale, left/right correct, no loud pop | v38, 2026-12-21 (`build/hw/audio-20261221-201824`) |
| PipeWire wired headphones: `n9-dac33` UCM, Speaker/Headphones default switching, independent card unbind/rebind | v38, 2026-12-21 |
| Headphone amplifier off after a forced reboot during playback, and after a crash once the driver loads (0051); without a driver it stays on | v40, 2026-12-21 (`build/hw/audio-v40-probe`) |
| PipeWire speaker and microphone, fixed UCM gain, playback interruption and reboot | v37a, 2026-12-21 |
| Raw ALSA loudspeaker, built-in stereo microphone, simultaneous playback/capture | v37 + the HiFi format fix (now 0048) hot-loaded (v37a built), 2026-12-20 |
| Boot, rescue initramfs, Debian over NFS, watchdogs, ROM RNG | 2026-12-16 (Phase 1a/1b) |
| Display: console on the built-in panel, blanks after 60 s, landscape | v14 / v15 |
| Battery gauge (bq27521, OCV-based capacity) | v15 |
| USB charging: TWL5031 BCC switch + guard, bq24153 at our limits | v16 / v17 |
| Bluetooth adapter (WL1273, LE firmware), pairing with the PC, power/rfkill cycles, re-probe | v19; clean RX under runtime PM: v20 |
| Bluetooth: lasting bond with the PC, RFCOMM, OBEX push to the phone, LE scan + connect | v20 (Task 5 session A) |
| Bluetooth: GATT read over LE, OBEX phone->host, PAN (bnep0, 0 % loss) | v21 (Task 5 session A) |
| Bluetooth: classic HID keyboard, LE HID keyboard (HoG), A2DP (SBC, clean), HFP signalling (mSBC) | v21 (Task 5 session B) |
| **Bluetooth Stage 1 complete** (summary under Current state) | v21 |
| Bluetooth: automatic recovery from a wedged chip (provoked), unload while wedged in <1 s | v22/v23 (Stage 2 session 1) |
| Bluetooth: LE `pair` during link setup (Finding 1 fix), BLE clicker (HoG), natural wedge recovered, stress (inquiry, power, 20 MB OBEX both ways, 10 min A2DP) | v24 (Stage 2 session 2) |
| Bluetooth: wedge during pure A2DP detected (0031) and recovered (0029) in ~5 s | v25 (Stage 2 session 3, again in session 4) |
| Bluetooth: UART2 without DMA (PIO) at 3.69 Mbaud: A2DP clean by ear, OBEX intact | v25-nodma (session 4; experiment, not the default) |
| Bluetooth: no UART line errors under load with runtime PM `auto` (suspend race fixed, 100 ms autosuspend) | v26 (Stage 2 session 7) |
| Bluetooth input devices cannot power the phone off (udev rule, logind watches only the power key) | rootfs, session 7 |
| **Bluetooth Stage 2 complete** (summary under Current state) | v26 |
| Touchscreen (maXTouch, factory NVM settings): taps within ~23 px, swipes, quiet idle IRQ | v29 (`build/hw/touch-20261219-121020`) |
| Keys: volume up/down (autorepeat, both together), power (powers Debian off) | v32 (`build/hw/keys-20261219-225541`) |

Not yet: A2DP to headphones (MOMENTUM 4 refused pairing), a Bluetooth mouse, SCO voice audio (later phase); telling headsets and
video cables from headphones; the chip wedge's own trigger (unknown; recovered automatically since v22), the
OBEX-push crash (open, see above), touchscreen edge accuracy (Nokia's settings, later),
modem, suspend, camera. Accelerometer: broken on this unit (deferred).

Patch stack (`kernel/patches/`): 0001-0004 DT basics (BCI off, NOLO/CAL read-only, ramoops,
ROM RNG); 0005-0011 display; 0012-0013 gauge; 0014-0017 TWL5031 BCC; 0018-0022 bq2415x + charger
DT; 0023 `hci_nokia` firmware by chip version, 0024 `hci_sync` tolerate broken LE states, 0025 `hci_nokia` LE states quirk (v19); 0026 8250_omap RTS after EFR, 0027 `hci_nokia` RTS-only runtime PM (v20); 0028 `hci_nokia` bounded TX drain wait + flush on close (v21; fixed and tested on a wedged chip in v23); 0029 `hci_nokia` automatic recovery from a wedged chip (v22); 0030 mgmt: Pair Device on an LE link still in `BT_CONFIG` waits for L2CAP (v24, Finding 1); 0031 `hci_nokia` checks a silent controller with a command (v25); 0032 `hci_nokia` no RTS drop while host-wakeup is high, 0033 `hci_nokia` 100 ms autosuspend (v26); 0034 touchscreen DT node (v28; axes v29); 0035 Wi-Fi DT node (v30); 0036-0038 `wlcore` TX-power and first-join fixes (v32); 0039 magnetometer supplies/matrix (v33); 0040 TWL VDD1/VDD2 scaling (v34); 0041-0044 CORE/PER retention (watchdog idle, thermal clock, DPLL3 locked, unused UARTs/USB host off; v35); 0045 modem held off (v36); 0046-0049 speaker amplifier, microphones and TWL4030 auxiliary devices/initial HiFi format (v37/v37a); 0050 and 0052-0057 TPA6140A2 match, DAC33 binding and OF match, N9 headphone machine driver and DT (v38; suspend ops and 0048/0049 swapped in v39), 0051 `tpa6130a2` shutdown at probe and reboot (v40); **0058 LOCAL** (whole-chip OneNAND read-only,
never upstream, always last). Debug-only, never in the series: `build/dbg-l3-sdma-dump.patch` (applied
by `build/build-dbg.sh`). None sent
upstream yet: the owner adds `Signed-off-by` first.

**Bluetooth Stage 2: done (2026-12-19, kernel v26).** Plan
`docs/superpowers/plans/2026-12-18-n9-bluetooth-stage2.md`, 8 hardware sessions on 2026-12-18.
Stage 3 (power) is **deferred to the suspend phase** (owner, 2026-12-18).

| Area | Result | Patches / where |
|---|---|---|
| Automatic recovery from a wedged chip | 1 reset per wedge, `hci0` back in ~1-3 s, bonds kept; a dead chip ends with `hci0` down, no loop | 0029 (sessions 1, 2) |
| Wedge during pure ACL (A2DP) | detected in ~5 s by a check command, then reset | 0031 (sessions 3, 4, 7) |
| Unload while wedged | <1 s (was 30.8 s: flow control off on close) | 0028 (session 1) |
| LE `pair` on a link still being set up (Finding 1) | kernel bug in MGMT `pair_device()`, fixed; bonds | 0030 (session 2) |
| BLE-only clicker (HoG) | bonds, keys, reconnects by itself | session 2 |
| Stress | inquiry 95/100, power 12/12, OBEX 20 MB both ways, A2DP 10 min | session 2 |
| UART line errors under RX | cause: RTS dropped while the chip wakes the host (runtime-PM race); 0 errors under load since the fix, RTS changes per 5 MB push 14 600 -> 10-14 | 0032, 0033 (sessions 5-7) |
| OBEX-push kernel crash (SDMA in-band error -> L3 `BUG_ON`) | 2 in ~39 pushes on v25, 0 in 60 on v26; cause not understood | watch with `v26-dbg` |
| SCO over HCI | possible (TI 0xFE10); not tested | Later phases, Phase 3 |
| Upstream | `kernel/upstream/bluetooth/` (cover + 10) and `kernel/upstream/serial/` (1), not sent | Task 6 |
| Whole-branch review | 3 Important + 2 regraded, fixed in v27 (not booted): stuck recovery flag, stale RX frame, `ti1273.bin` fallback, user channel guards, cover letter wording; 7 minors deferred (Next steps 1) | v27 |

Stage 2 rulings worth keeping (from the ledger `.superpowers/sdd/2026-12-18-n9-bluetooth-stage2/`, deleted
after the merge on 2026-12-19):
- **0031's design**: not a drain-timeout reset (with CTS held the kfifo fills and `nokia_dequeue()` is never
  called again) and not a plain silence timer (a peer that went away keeps a link silent up to its supervision
  timeout, 40.9 s; a reset then drops every other link). Instead: data queued and nothing received for 3 s ->
  HCI Read Local Version; a stuck chip lets it time out and 0029 resets.
- **RX resync**: fixed at the cause (0032/0033, the RTS race), not with a resync patch. If a desync from
  another cause shows up, only ERTM and 0029 recover it.
- **0029's stale frame** is dropped with a flag (`NOKIA_RX_RESYNC`, set in `nokia_reset()`, consumed in
  `nokia_recv()`), not a free in `nokia_reset()`: `nokia_recv()` runs from the tty flip-buffer work with no
  lock shared with setup. Bytes still in the flip buffer after the flag clears can start one garbage frame.
- **Not patched, not seen**: finishing TX before power-off (no PM usage-count warning in any log); ignoring
  serdev breaks (the breaks were real RX loss from the RTS race, 0 since 0032).
- **Series order**: core first (hci_sync, MGMT), then hci_nokia in its tested order; the cover letter groups by
  theme. Reordering would ship hand-rewritten patches no hardware ran (0033 edits 0028's `nokia_dequeue()`).
- **Mail headers**: real `To:`/`Cc:` from get_maintainer only (no git-fallback authors; the tree's history is
  shallow), plus linux-omap on the serial patch; serial is one patch without a cover letter.
- **The OBEX/SDMA crash** is not raised in the series: it is not in the series' code, 0 in 60 pushes on v26.
- No failing-test-first step for any hci_nokia change: there is no host harness; the tests are the hardware
  sessions.

**Bluetooth Stage 1: done (2026-12-18, kernel v21).** Stock trixie BlueZ 5.82 + PipeWire on
our kernel; the WL1273 (ver_id 0xd1, LE firmware) runs at mainline's 3.69 Mbaud with UART2 DMA on.

| Area | Result | Patches / where |
|---|---|---|
| Bring-up: firmware by chip version, LE states quirk | adapter up, scans, pairs | 0023, 0024 (core), 0025 |
| Receive errors under runtime PM | fe/pe/brk 0 through every session since v20 | 0026 (8250_omap), 0027 |
| Unload on a wedged chip | no D-state hang; checked in code, not yet on a wedged chip | 0028 |
| Power cycles, rfkill, re-probe, missing firmware file | pass (Review Focus 1, 2, 4, 5) | Task 4 |
| Bond, RFCOMM, OBEX both ways (3 MB, sha256 ok), PAN, GATT read, LE connect | pass with the host peer | Task 5 session A |
| Classic HID keyboard, LE HID keyboard (HoG), A2DP to a speaker (clean), HFP signalling | pass with the owner's devices | Task 5 session B |
| Rootfs: firmware, BlueZ, PipeWire, user `n9`, obexd drop-in | in `scripts/build-rootfs.sh` and the overlay | Tasks 1, 5 |

Open from Stage 1 (none blocking): the chip **wedged twice on v20** (after LE activity to the
dual-mode PC, then a BR/EDR Create Connection timed out and RX went silent) and never on v21, so its
trigger and 0028's recovery path are unseen on hardware; LE `pair` fails when the link is still being set up (Finding 1 below, workaround `connect`;
cause found in Stage 2 Task 3, fixed in v24 by 0030); MOMENTUM 4 headphones
refused pairing; no Bluetooth mouse tested. Not needed after all: UART2 without DMA and a separate
3.69 Mbaud opt-in (mainline already runs at 3.69 Mbaud; A2DP and 3 MB OBEX were clean). Upstream:
0023-0028 not sent (the owner adds `Signed-off-by`).

**2026-12-19 ~10:23-10:31 phone time (UTC; host 11:23-11:31 CET) (hardware, v27-dbg): Stage 2, hardware session 9, the review fixes.**
- Log `build/hw/bt-20261219-s9/` (gitignored): `boot.log`, `catcher.log`, `dmesg-stream.log`, `h2p.sh`,
  `t1-idle-wedge.log`, `t2a-down-while-wedged.log`, `t2b-wedge-after-down.log`, `t2c-down-at-timeout.log`,
  `t3-rfkill-power.log`, `t5-obex.log`, `t6-fallback.log`. Catcher armed (`NOLO_WAIT=7200`, from ~11:23 CET),
  `panic_on_oops=1`, battery 99 %, `hci_nokia` srcversion 1EC7C69B8550FC4230E7D8F. Peer: the PC only.
- Phone helpers (new, on the live root): `/root/wedge.sh` (checks the port is active, then UART2 MCR = 0x11,
  LOOP + RTS off) and `/root/snap.sh` (time, hci0 state, RX/TX errors, Powered). **Wedging needs
  `serial0-0` held active**: `echo on > /sys/bus/serial/devices/serial0-0/power/control` before `wedge.sh`
  (back to `auto` after). Otherwise the next command's runtime resume rewrites MCR and undoes the LOOP bit
  (MCR 0x11 -> 0x03, no timeout, seen at 10:24:18). The trigger is one command: `hcitool cmd 0x04 0x0001`.
- **Test 1, idle wedge (10:25:12): pass.** command tx timeout -> "controller not answering, resetting" ->
  hardware error -> back UP, Powered: yes, discovery finds devices. **No `Frame reassembly failed`** (sessions
  1-7 logged one per recovery): fits the stale-frame fix (0029).
- **Test 2, `hciconfig hci0 down` while wedged: pass.** Down 1.6 s after the command (before the 2 s timer):
  plain close, clear MCR, up OK; the next wedge recovers (10:26:11). Then 5 races with the down at
  1.95/2.0/2.02/2.05/2.1 s: the first two closed before the timer, the other three reset while still up; every
  up OK. The exact window from review finding 1 (timer firing after HCI_UP is cleared, which would print
  "command tx timeout" with no "resetting") was **not hit**: the code fix is unproven on hardware, but nothing
  got stuck.
- **Test 3, rfkill x3 + power off/on x3, then a wedge: pass.** All Powered: yes; the wedge recovers.
- **Test 5, OBEX 3 x 5 MB host->phone: pass.** sha256 3/3, 35-38 s each, no fe/pe/brk, HCI errors 0, no
  L3/oops, UART2 port never suspended.
- **Test 6, firmware fallback: pass.** `ti1273_le.bin` renamed on the live root and the driver rebound: "nokia/ti1273_le.bin
  not found, trying nokia/ti1273.bin", then init fails on LE Read Supported States (-38: no quirk without the
  LE file), `hci0` DOWN, no reset loop. Stage 1 saw an HCI Reset timeout with that file instead; either way
  the N9 needs the LE file. File restored, rebind -> UP, Powered: yes.
- **Test 4, a wedge during A2DP (10:35:43, owner present, ULT FIELD 3 at sink 0.15, `pw-play --volume 0.5`):
  pass.** `t4-wedge-a2dp.log`. 0x1001 timeout 5.2 s after the wedge -> one reset; `hci0` back ~0.6 s later; the
  speaker reconnected by itself ~26 s after; all 5 loop plays rc=0; HCI errors 0, no fe/pe/brk; the owner:
  "super clear, playing normally". Two notes:
  - one `Frame reassembly failed (-84)` 0.4 ms after the hardware error, as in session 7, but none in Test 1.
    Reading (not proven): `nokia_close()` turns flow control off, so the ACL bytes still queued go out and the
    LOOP wedge echoes them back as RX; with an idle link nothing is queued. A wedge-method artifact, before the
    recovery's setup, so not what 0029's stale-frame drop covers; the setup's negotiation was fine.
  - **the chip sent Hardware Error 0x23 itself**, ~70 ms after the recovery's setup finished (first one in any
    log). 0029's hw_error path reloaded again, back in 0.55 s. Cause unknown (maybe the speaker paging during
    setup); one occurrence, recorded, not chased.
- Session ended 10:38:33: `snap.sh` clean, catcher and `dmesg -w` stream stopped, `systemctl poweroff`.

**2026-12-18 ~22:02-22:47 phone time (UTC; host 23:02-23:47 CET) (hardware, v26-dbg): Stage 2, hardware session 8, the crash hunt.**
- Log `build/hw/bt-20261218-s8/` (gitignored): `loop.log`, `h2p.sh` (push without tracing), `dmesg-stream.log`,
  `catcher.log`; btmon `/root/btmon-s8.snoop`. Catcher armed, `panic_on_oops=1`, btmon with
  `-p StandardOutput=null`, battery 99-100 %. Peer: the PC only.
- **56 x 5 MB host->phone OBEX pushes, no crash**: all sha256 match, rc 0, 37-41 s each, HCI errors 0,
  no reset, no `l3`/oops line. With session 7's 4: **60 clean pushes on v26**, against 2 crashes in ~39 on
  v25 (by chance at v25's rate: ~4 %).
- **UART2's port never runtime-suspends while open**: `4806c000.serial` `runtime_suspended_time` 27013 ms
  before the first push and after the 56th (the reading in Next steps 1 holds).
- SDMA channels (debugfs): `dma0chan21`/`22` = UART2 rx/tx, `23` = SHAM rx, McSPI x4 and MMC2 0-19, two
  "in-use" (20, 24).
- Reading: the crash came only on v25, i.e. with ~14 600 RTS changes per push (each in an LCR 0xbf window,
  where offset 0 is DLL, not RHR) and ~7 300 serial0-0 suspend/resume cycles; v26 removed both. How that
  would give an SDMA in-band error is not understood, so this is a strong correlation, not a cause.
- Ended with `systemctl poweroff` at 22:47:39, catcher stopped first, battery 100 %. Session 3's load (LE
  clicker + speaker + PC, a wedge recovery, then pushes) not repeated: next session, then the rest of Stage 2.

**2026-12-18 ~21:35-21:52 phone time (UTC; host 22:35-22:52 CET) (hardware, v26-dbg): Stage 2, hardware session 7, the RX fix.**
- Log `build/hw/bt-20261218-s7/` (gitignored): `rxtrace-load-{1..4}.txt`, `wedge-a2dp.log`, `uartpoll-s7.log`,
  `btmon-s7.snoop`, `s7-kernel-journal.log`, `s7-boot1-kernel-journal.log`. Catcher armed, `panic_on_oops=1`,
  battery 99-100 %. Peers: the PC, the ULT FIELD 3 (sink at 15 %: **the owner asked for a much lower speaker
  volume**: `wpctl set-volume @DEFAULT_AUDIO_SINK@ 0.15` + `pw-play --volume 0.5`), the Free3-R clicker.
- **The RX fix works:** 4 x 5 MB pushes with session 6's load (btmon to NFS + poller), traced: sha256 all
  match, **0 line errors** (session 6 on v25: 6 in 4), **10-14 RTS changes per push** (v25: ~14 600), no
  RTS drop with a wakeup IRQ inside the suspend callback, 0 HCI errors. Times 44, 38, 40, 67 s (the 67 s
  not examined). ~8 200 `rpm_suspend` events per push are autosuspend checks that return early.
- Regressions pass: inquiry clean; A2DP 4 x 30 s, owner: "super clean"; clicker 72 input events; a provoked
  wedge during A2DP (MCR 0x11 at 21:48:46.2) detected and reset at 21:48:51.4 (5.2 s), speaker and clicker
  back by themselves, the loop played on (5/5 rc=0), owner: "clean, no issues". "Tested on" added to 0032/0033.
- **New: the phone powered itself off** (21:45:02 `systemd-logind: Power key pressed short` -> Powering off,
  3 s after an A2DP start; not a crash, pstore unchanged). logind watched **Bluetooth input devices as power
  buttons** (udev's 70-power-switch.rules tags every key device: the speaker's AVRCP input and the clicker's
  keyboard); one of them sent KEY_POWER (which one unknown). Fix: `rootfs/overlay/etc/udev/rules.d/
  71-n9-bt-no-power-switch.rules` (`ID_BUS=="bluetooth"` -> `TAG-="power-switch"`; **it never worked,
  replaced 2026-12-19 by `70-power-switch.rules`, Next steps 1a/4a item 2**), also on the live root;
  after it logind watches only `twl4030_pwrbutton`.
- The OBEX crash did not recur (4 pushes; ~39 pushes since the first crash, 2 crashes).
- Ended with `systemctl poweroff` at ~21:52, catcher stopped first, battery 100 %.

**2026-12-18 ~21:14-21:35 phone time (UTC; host 22:14-22:35 CET) (hardware, v25-dbg): Stage 2, hardware session 6, RX-error trace + the crash caught.**
- Log `build/hw/bt-20261218-s6/` (gitignored): `rxtrace-{auto-1,auto-2,load-3..6}.txt` (ftrace), `rxtrace.sh`,
  `rxtrace-ana.py`, `h2p.sh`, `dmesg-ramoops-1.txt` (the crash), `btmon-s6.snoop`, `uartpoll-s6.log`,
  `s6-kernel-journal.log`. PC peer only, `power/control` = `auto`, battery 99-100 %.
- **H1b confirmed: every line error is the runtime-suspend race.** 6 x 5 MB pushes under kprobes
  (`serial8250_read_char` with an LSR error bit, `__omap8250_set_mctrl`), the wakeup IRQ and serial0-0's rpm
  events. ~7300 suspend/resume cycles per push (one per ACL burst, ~2 ms apart); RTS drops 91 µs-10 ms
  (median 213 µs) after host-wakeup falls. Pushes 1-2 without btmon/poller: 0 errors; 3-6 with btmon to
  NFS + 0.5 s poller (as session 5): 6 errors (`lsr` 0xed/0xe5/0xe9 = PE and/or FE), **all 6 in the same
  sequence**: the kworker enters `rpm_suspend` (usage 0), the chip raises host-wakeup 30-60 µs later and
  starts sending (RTS still up), the callback's RTS drop lands 60-270 µs after the IRQ and the byte on the
  wire meets LCR 0xbf. Races (wakeup IRQ inside the suspend callback): 1-8 per push, 16 in pushes 1-4,
  2 errors; the kernel is VOLUNTARY-preempt, so the IRQ thread cannot stop a suspend already running.
- **The OBEX crash came back and was caught** (21:18, start of push 3, unloaded run): `In-band Error seen
  by SDMA_RD at address 0`, `WARN` in `omap3_l3_app_irq`, then its `BUG_ON` for an L3 **timeout** ->
  "Fatal exception in interrupt" -> catcher rebooted v25-dbg; record in `/var/lib/systemd/pstore/`
  (systemd-pstore moves `/sys/fs/pstore` there at boot; **look there, not in /sys/fs/pstore**). Not a
  Bluetooth code path: some SDMA channel read address 0 (a bad source address) or a target with its
  clocks off. SDMA users: McSPI x4, MMC2, SHAM rx, UART2 rx/tx, two unnamed "in-use". Note: **UART2's own
  `autosuspend_delay_ms` is 0** (8250_omap sets -1 only for ports without a serdev child), so the UART
  port itself can runtime-suspend while open.
- Ended with `systemctl poweroff` at ~21:35, catcher stopped first, battery 100 %.

**2026-12-18 ~20:50-21:05 phone time (UTC; host 21:50-22:05 CET) (hardware, v25-dbg): Stage 2, hardware session 5, runtime PM `on` vs `auto`.**
- Log `build/hw/bt-20261218-s5/` (gitignored): `runs.txt` (push, mode, UTC start/end, result),
  `h2p-{on,auto}-N.txt`, `uartpoll-*.log` (copied from the phone), `btmon-s5.snoop`, `s5-kernel-journal.log`,
  `dmesg-stream.log`, `srej.txt`. One boot of v25-dbg, catcher armed, `panic_on_oops=1`, btmon with
  `-p StandardOutput=null`, battery 99-100 %. Peer: the PC only (clicker off, so **no LE link**).
- 16 x 5 MB host->phone OBEX pushes, 37-41 s each, `serial0-0/power/control` alternating `on`/`auto`
  (on first in round 1, auto first in round 2). All sha256 match, rc=0, no reset, HCI errors 0, no crash.
- **Line errors: `on` 0 in 8 pushes; `auto` 7 in 8** (pe x4 in round 1; fe, brk, fe in round 2).
  Round 2's two fe ticks did damage: 21:00:47.7 `ACL packet for unknown connection handle 192` (a
  corrupted byte reached HCI with DMA on) and 21:03:58.96 13 x `Frame reassembly failed (-84)`.
  The two pe ticks in push 6 match lone SREJs exactly (20:55:12.0, 20:55:24.98).
- Not line errors: each push has one burst of 19-57 SREJs ~9 s before its end, **in both modes**. It is
  ERTM local busy: the phone sends RNR (obexd behind, writing to the NFS root), the in-flight frames
  are dropped, then RR(P) and an SREJ per dropped frame. So count only lone SREJs (and the
  session 4 analysis counted single SREJs only, fine).
- So no LE link is needed for the errors; the cause is in the runtime-PM path (0027's RTS toggle on
  suspend/resume, or the chip's side around `host-wakeup`).
- Ended with `systemctl poweroff` at 21:05:49 (off the network in ~9 s), catcher stopped first, battery 100 %.

**2026-12-18 ~20:13-20:41 phone time (UTC; host 21:13-21:41 CET) (hardware, v25-nodma + v25-dbg): Stage 2, hardware session 4.**
- Log `build/hw/bt-20261218-s4/` (gitignored): `a2dp-nodma.log`, `h2p-nodma-le{1,2}.txt`, `wedge-a2dp.log`,
  `h2p-dbg-{1..9}.txt`, `dmesg-stream-{nodma,dbg}.log`, `catcher*.log`; on the live root btmon
  `/root/btmon-s4-{nodma,dbg}.snoop`, kernel journals `/root/s4-{nodma,dbg}-kernel-journal.log`. Two boots: v25-nodma, then
  `systemctl reboot` into **v25-dbg through the armed catcher** (so 7.4 reboots do reach NOLO's USB mode
  when the catcher polls). `kernel.panic_on_oops=1` set on v25-nodma too. Battery 99-100 %.
- **v25-nodma:** 2 min A2DP to the ULT FIELD 3, 4/4 rc=0, 0 line errors, owner: "completely clear".
  OBEX 5 MB x2 with the clicker (LE) up: sha256 match, 66-67 s, **brk +1 per push, no fe/pe/oe**.
- **v25-dbg (DMA):** clicker + speaker, A2DP, a provoked wedge (MCR 0x11 at 20:23:02.7): command 0x1001
  tx timeout + reset at ~5 s, 3/3 plays rc=0, both devices back, 0 HCI errors (0031's second hardware pass).
  Then **9 x 5 MB pushes from the PC (6 alone, 3 with A2DP playing): all sha256 match, 0 HCI errors,
  no crash, no lockup/hung-task/workqueue/list warning, no D state.** Line errors over the 9: fe 1,
  pe 3, brk 3 (counts pooled with the wedge's reset noise; no `oe`). So the session 3 crash has not come back in
  16 pushes since; cause still unknown.
- **A2DP + OBEX at once: the owner heard stutter.** CPU 0 % idle (pw-play, btmon to NFS, obexd,
  bt-obex, the 0.5 s poller), the push slowed from 65 to 112 s; all 8 plays rc=0. The owner: a 2011
  phone, accept it if it is CPU (it is, with this harness); not chased.
- Ended with `systemctl poweroff` at 20:41:39 (off the bus in <25 s), catcher stopped first, battery 100 %.

**2026-12-18 ~19:04-20:02 phone time (UTC; host 20:04-21:02 CET) (hardware, v25 + v25-nodma): Stage 2 Task 5, hardware session 3.**
- Log `build/hw/bt-20261218-s3/` (gitignored): `a2dp-normal*.log`, `wedge-a2dp.log`, `wedge2.log`,
  `h2p-*.txt` (one per OBEX push), `reboot-prevboot.log`, `dmesg-stream*.log`, `a2dp-nodma.log`; helper
  `h2p.sh TAG MB` (one 5 MB host->phone push with 0.5 s UART2 polling, prints counters + sha256). btmon
  `/root/btmon-s3b.snoop`, `/root/btmon-s3-nodma.snoop` on the live root. Three boots (v25, v25 again after
  the crash, v25-nodma). Battery 99-100 %. Devices: ULT FIELD 3, Free3-R clicker, Keychron (off
  half-way), the PC.
- **Harness trap: btmon in a systemd unit logs every packet to the journal**, and the journal is on the
  NFS root over USB: during A2DP the CPU hit 0 % idle (52 % sys, 35 % softirq, 1.4 M musb IRQs,
  journald in D state, the journal grew to 864 MB) and **the owner heard stutter**. Always start it as
  `systemd-run --unit=btmon-cap -p StandardOutput=null btmon -w <file>`. (Session 2's command had the same
  flaw.) With that, A2DP takes ~46 % CPU (DMA) / ~36 % (no DMA) and plays clean (4/4, owner: fine).
- **Step 1 pass:** normal use (clicker + Keychron LE, speaker A2DP, OBEX): 0031's "controller silent,
  checking it" never fired, 0 resets, 0 HCI errors.
- **Step 2 pass (Review Focus 4):** wedge during A2DP (`serial0-0/power/control` = `on`, MCR 0x11 at
  19:21:11.4): "controller silent, checking it" 19:21:14 -> `command 0x1001 tx timeout` + "controller not
  answering, resetting" 19:21:16 -> setup done 19:21:17; clicker reconnected 19:21:23, the speaker's A2DP
  transport resumed 19:21:42, the playback loop finished (3/3 rc=0); no D state, PipeWire/WirePlumber 0
  restarts, HCI errors 0. 0031 needs its "Tested on" paragraph (not added yet).
  Note: the port's PM files are `/sys/bus/serial/devices/serial0-0/power/`, not `serial0-0/../power`.
- **Step 3, UART fe/pe** (5 MB host->phone pushes, all sha256 match, no `oe` anywhere):

  | Image | LE link | Pushes | Line errors | Time per 5 MB |
  |---|---|---|---|---|
  | v25 (DMA) | clicker | 4 (+1 crashed) | pe +2 in 4 pushes | 51-66 s |
  | v25 (DMA) | none | 2 | 0 | 42 s |
  | v25-nodma (PIO) | clicker | 2 | pe +1, brk +1 | 53-57 s |

  So **not a DMA error-attribution artefact** (PIO counts too), and it follows an LE link being up (small
  counts: a hypothesis, not proven). Plan reading: "both count: a real line problem, look further". Ideas:
  the WL1273 sends LE events in the gaps of a busy BR/EDR RX stream; check the baud/clock (3.69 Mbaud from
  48 MHz: 48e6/13 = 3.692 MHz, divisor exactness) and whether the errors line up with LE connection events
  in btmon. No payload byte was hit (hcierr 0, sha256 match), so H4 framing seems to catch them.
- **New: kernel crash during an OBEX push (v25, DMA).** Second 5 MB push after the wedge recovery, links:
  clicker (LE), speaker (ACL) and the PC (ACL, it had connected AVRCP at 19:23:28). 1 MB had arrived (file
  mtime 19:25:37), the poller's last line 19:25:35, then the phone reset at **19:25:47.9** (host USB
  disconnect), i.e. ~10 s later = `panic=10`, not the 30 s watchdog. The NFS journal ends at 19:25:15
  (journald lags); pstore was empty because the phone went NOLO -> Harmattan before we booted v25 again.
  **Not reproduced:** the same push again, a provoked wedge + recovery + two pushes, two pushes without LE,
  two on no-DMA: 7 clean. Suspects: 0031 (new in v25: delayed work armed per TX packet, cancelled per RX)
  or anything else on the OBEX RX path; nothing proves either. **Catch it next time:** keep
  `build/reference/wait-nolo.sh <image>` armed in the background during every test: after a panic NOLO's
  USB mode (0105) shows for ~2.5 s, the catcher boots our kernel at once and the panic stays in
  `/sys/fs/pstore` (`PSTORE_CONSOLE=y`). Also stream `dmesg -w` to the host. The kernel has no
  soft/hard lockup detector (`SOFTLOCKUP_DETECTOR` off): consider turning it on for debugging.
- **`systemctl reboot` from 7.4 did reach NOLO's USB mode** (0105) with the catcher armed and booted
  v25-nodma without the owner: the older note that 7.4 reboots skip NOLO needs a re-check (maybe it
  depends on the catcher already polling).
- Not done: the owner was away during the no-DMA A2DP run (4/4 rc=0, no `oe`, no new line errors, CPU
  64 % idle), so it was not judged by ear: repeat. My `pkill -f` on the host killed its own shell again
  (no phone effect): never use it.
- Ended with `systemctl poweroff` at 20:02:41 (off the network in 9 s), battery 100 %. Journal
  vacuumed to 32 MB.

**2026-12-18 ~17:03-18:21 phone time (UTC; host 18:03-19:21 CET) (hardware, v24): Stage 2 Task 4, hardware session 2.**
- Log `build/hw/bt-20261218-s2b/` (gitignored; `snap.log`, `stress-*.log`, `natural-wedge*`,
  `uartpoll-5mb.txt`, `wedge-a2dp*.log`); btmon `/root/btmon-s2b.snoop` and kernel journal
  `/root/s2b-kernel-journal.log` on the live root. Battery 100 % throughout. Ledger
  `.superpowers/sdd/2026-12-18-n9-bluetooth-stage2/progress.md` has each step.
- **BLE clicker (Free3-R, HoG): pass.** Plain `pair` bonded (fresh-link path), no Security Request.
  Buttons: KEY_VOLUMEUP, KEY_VOLUMEDOWN, KEY_HOMEPAGE ("Free3-R Keyboard"; a "Stylus" pointer node stays
  silent). Off/on: reconnects in ~6 s by itself, inputs come back.
- **Finding 1 fix (0030): confirmed.** Keychron removed, `scan le` + `pair`: the race happened on its
  own (Pair Device 37 ms after LE Connection Complete, LE Read Remote Used Features still pending =
  `BT_CONFIG`). Pair Device now waits for SMP (Success after 2.1 s) and bonds; 86 keys in `evtest`.
- **Natural wedge, recovered by 0029 unattended** (17:07:47): at the end of a BR/EDR scan, Stop
  Discovery -> Inquiry Cancel OK -> **LE Set Scan Enable (disable, 0x200c) never answered**, two LE HID
  links up. tx timeout -> reset -> firmware reloaded, `hci0` back in ~0.7 s, the clicker and Keychron
  reconnected. Same signature as both v20 wedges (0x200c after BR/EDR activity).
- **Stress** (`scripts/bt-stress.sh`): inquiry 100: ok 95 (empty rounds: only 1-3 discoverable BR/EDR
  devices nearby), 0 errors, no wedge. power 12: 12/12 `Powered: yes`, 0 errors; kernel Set Powered
  off 3-38 ms / on 124-329 ms (the script's 2.2-3.7 s wall time is mostly two `bluetoothctl` starts at
  ~0.7 s each). OBEX 20 MB: host->phone sha256 ok (251 s, ~82 KB/s), phone->host sha256 ok (263 s).
  A2DP 10 min to the ULT FIELD 3: owner "crystal clear", one very short crackle once; no UART/HCI error.
- **New: UART line errors under sustained RX.** During the 20 MB host->phone push: fe 1, pe 8, brk 1;
  a 5 MB re-run with 0.5 s polling: fe +1, pe +4 mid-transfer with the port runtime-active (not a PM
  edge). hcierr 0, 0 frame reassembly errors, **sha256 intact** both times (OBEX has no checksum, so no
  payload byte was hit). Stage 1's 3 MB push had none (no LE HID links up then: a hypothesis). TX-heavy
  loads (A2DP, phone->host) added none. Task 5's line-error row now reads "seen".
- **New: Review Focus 4 fails, a wedge during pure A2DP is not detected.** Wedge held (MCR 0x11, port
  held active) during playback: 145 s, no reset. 0029 triggers only on an HCI command timeout; A2DP sends
  only ACL, and the core's `link tx timeout` (45 s) is checked only when new ACL is queued (a blocked
  `pw-play` queues none). In a first, unheld run it fired after 87 s and killed the link. After release
  everything came back: speaker reconnect + playback, PipeWire/WirePlumber 0 restarts, no D state.
  Candidate fix (owner to rule): a timeout in 0028's bounded TX-drain wait also calls `hci_reset_dev()`.
- Harness, fixed on hardware: bluetoothctl colours `[NEW]`/`[CHG]` (strip ANSI); `bt-obex -s` reads
  Accept on stdin (`yes |`, stop with SIGKILL) and starts obexd on demand (wait for the OBEX Object Push
  UUID); KDE saves pushes to `~/.cache/obexd` and its prompt times out after 60 s; `bt-obex -p` exits 0
  on a failed transfer. The host had lost its bond to the phone again (host `Paired: no`): removed both
  sides, re-paired over BR/EDR with `bt-peer.py agent`. My `pkill -n bluetoothctl` killed the fifo agent
  once (restart: `systemctl reset-failed btctl` + the `systemd-run` line): never pkill on the phone.
- Not done: MOMENTUM 4 (owner skipped), forced `connect`+`pair` race (the natural race covered it).
- Ended with `systemctl poweroff` (off the network in ~18 s). Bonded on the phone: the PC (re-paired),
  Samsung keyboard, Keychron (re-paired), ULT FIELD 3, Free3-R clicker.

**2026-12-18 ~16:21-16:50 phone time (UTC; host 17:21-17:50 CET) (hardware, v22 + v23 module): Stage 2 Task 2, hardware session 1.**
- Log `build/hw/bt-20261218-s2a/` (gitignored): `snap.log`, `wedge*.log`, `dead*.log`, `unload*.log`,
  `natural*.log`, `finding1*`, `btmon-s2a.snoop`, `s2a-kernel-journal.log`. Battery 100 % throughout.
  Ledger `.superpowers/sdd/2026-12-18-n9-bluetooth-stage2/progress.md` has each step.
- **Synthetic wedge:** hold UART2 active (`echo on > /sys/bus/serial/devices/serial0-0/power/control`,
  check `runtime_status` = `active`), then `busybox devmem 0x4806c010 8 0x11` (MCR: LOOP on, RTS off;
  idle value 0x03). TX stalls (LSR 0x00). The rootfs has no `devmem` command: use `busybox devmem`.
  **Never touch the registers while the port reads `suspended`.** Set `power/control` back to `auto` after.
- **Step 1 pass:** cold boot, `hci0` UP RUNNING and in `bluetoothctl list` (Review Focus 1).
- **Step 3 pass (3 wedges, Samsung keyboard connected):** `command 0x200c tx timeout` -> `controller not
  answering, resetting` -> `hardware error 0x00, reloading firmware` -> UP in ~2-3 s, `Powered: yes`,
  exactly one reset each, the keyboard reconnected by itself with its stored key, 344 key presses
  after the first, scans 4-5 devices, errors 0, no D-state task. One `Frame reassembly failed (-84)`
  per recovery (noise while the chip resets; line counters stay 0).
- **Step 4 pass (Review Focus 2):** chip held dead for 20 s -> one reset, setup `CTS not received` /
  `Reset failed: -110`, `hci0` DOWN, no loop. **Known limit:** after a failed recovery,
  `bluetoothctl power on` fails (bluetoothd: `Invalid Index`; mgmt hides an index with `HCI_SETUP`
  set), while **`hciconfig hci0 up` brings it back** (`Powered: yes`); a re-probe also works.
  (The test's LOOP bit survives a failed setup, because the baud rate is already the init rate and the
  UART registers are not rewritten: write MCR 0x03 by hand to play "chip alive again".)
- **Step 5 failed on v22, fixed (v23):** unloading while wedged returned (no D state) but took
  **30.8 s**: `ttyport_close` -> `tty_port_close_start` -> `uart_wait_until_sent` waits out
  `closing_wait` for bytes stuck in the UART **FIFO** behind autoCTS; 0028's
  `serdev_device_write_flush()` empties only the software buffer. Fix folded into **0028**:
  `nokia_close()` also turns flow control off. With the new module: **0.8 s**, twice, re-probe UP;
  recovery re-checked with it.
- **Step 6:** no natural wedge in 10 cycles of LE scan + GATT read to the PC + a BR/EDR connect
  (5x `bluetoothctl connect`, which the PC answered `br-connection-canceled`; 5x `l2ping` 3/3).
- **Step 7, Finding 1:** reproduced once (`auth failed 0x05`, `Paired: yes, Bonded: no`), then
  `pair` **succeeded twice** with heavier debug logging (the Keychron is now bonded). The kernel did
  the same in all three: `pair_device` -> Pairing Request -> an early `le_pairing_complete_cb status
  0` -> `tk_request` -> user confirm; the failing run differed in that the **LE connection was
  already being set up** (bluetoothd auto-connect after the scan) when Pair Device arrived, and
  `smp_conn_security` ran with no SMP context (`conn 00000000`); bluetoothd then sent a negative
  confirm reply. **No Security Request from the keyboard in any of the three runs**, so the session B
  explanation needs revisiting. Kernel log lines with function names are in journald
  (`s2a-kernel-journal.log`): the 16 KB dmesg buffer overflows with `l2cap_core` debug on.
- Tooling: `pgrep -f`/`pkill -f` on the host matched its own shell again (killed the command);
  use `ps -eo pid,args | grep "[b]t-peer.py"`. The phone's `bc` is missing: use `$(( ))`.
- Ended with `systemctl poweroff` (off the network in ~9 s). Bonded on the phone: the PC, Samsung
  keyboard, Keychron, ULT FIELD 3.

**2026-12-18 ~14:12-15:31 phone time (UTC; host 15:12-16:31 CET) (hardware, v21): Task 5 session B done.**
- Log `build/hw/bt-20261218-sessB2/` (gitignored; `snap.log` has before/after snaps per device);
  phone btmon captures `/root/btmon-sessB2b.snoop` and `/root/btmon-sessB2c.snoop` on the live root.
  Two boots (the owner powered the phone off by mistake after the first). Battery 100 % throughout.
- An earlier session B attempt the same afternoon (host 14:47-15:05, log `build/hw/bt-20261218-sessB/`,
  never written up) got the Samsung keyboard connected but not bonded, and hit the Keychron failure below.
- **Result table** (all 0 HCI errors, UART2 fe/pe/brk 0, no wedge; ~1.8 MB TX by the end):

  | Profile | Peer | Result |
  |---|---|---|
  | Classic HID keyboard | Samsung EJ-CT800 (SSP passkey entry) | pass: bonded (authenticated key, stored), reconnects on a key press, 129 key presses in `evtest` |
  | LE HID keyboard (HoG) | Keychron V3 Max (LE, legacy Just Works) | pass: bonded, keyboard + mouse uhid inputs, 262 key events |
  | A2DP | Sony ULT FIELD 3 | pass: SBC, `a2dp-sink`, 30 s WAV via `pw-play` as `n9`, owner: clean; ~1.6 MB over the UART during playback |
  | HFP/HSP signalling | Sony ULT FIELD 3 | pass: `headset-head-unit`, mSBC, sink + mic source appear; back to A2DP. No SCO audio opened (later phase) |
  | A2DP | Sennheiser MOMENTUM 4 | not done: the headphones answer the IO capability reply with "Pairing Not Allowed" (0x18), 3 tries; plain ACL connects. Retry with Bluetooth off on the owner's other devices |
  | Mouse | none | not done (no Bluetooth mouse at hand; the Keychron's mouse interface appeared) |
- **Agent harness that works** (no tty needed): `systemd-run --unit=btctl sh -c 'tail -n0 -f /root/btctl.in |
  bluetoothctl --agent KeyboardDisplay > /root/btctl.out 2>&1'`, then append commands (`power on`,
  `pairable on`, `default-agent`, `pair <addr>`, `yes`) to `/root/btctl.in` and read `btctl.out`.
  Helpers on the live root: `/root/pairpk.sh <name-regex> [le]` (scan, pair, print the passkey at once),
  `/root/connpk.sh <name-regex>` (LE: remove, `scan le`, `connect` instead of `pair`, answer yes),
  `/root/pkwatch.sh` (passkey to the console; unused in the end, the passkey was given in chat).
  The keyboard gives 30 s for passkey entry. `pgrep -f`/`pkill -f` over ssh match their own command
  line: twice this killed the session's own ssh or the btmon capture.
- **Finding 1 (LE pairing, kernel/BlueZ interplay):** `pair` to the Keychron fails every time with
  `auth failed 0x05` and leaves `Paired: yes, Bonded: no`. btmon: the keyboard sends an SMP Security
  Request as soon as the link is up; the kernel answers MGMT Pair Device with **Success 7 ms after the
  command, before SMP ran**; bluetoothd marks the device paired; when the real Just Works confirm
  (hint 1) comes, BlueZ 5.82 `device_confirm_passkey()` sees a "paired" device and its default
  `JustWorksRepairing = never` sends a negative reply -> SMP "Passkey entry failed". Workaround: LE
  `connect` (not `pair`), the agent answers "Accept pairing" -> bonded. Upstream-worthy; which path in
  `pair_device()`/`hci_conn_security()` returns 1 early is not pinned down yet (pairing already started by
  the Security Request is the suspect). Stage 2 plan item. **Resolved in Stage 2 Task 3 (v24,
  patch 0030; see Next steps 1):** the Security Request was not the cause (none in the Stage 2
  captures). Pair Device came while the LE link was still in `BT_CONFIG`, so `smp_conn_security()`
  hit `!conn` (no L2CAP yet) and returned 1; the rest of this paragraph (bluetoothd thinks it is paired,
  negative reply to the confirm) follows from that.
- **Finding 2:** the first Keychron bond never reconnected (no advertising heard for minutes; LED
  blue on key press). A second bond (owner re-entered pairing) stayed connected and worked. Probably
  keyboard-side; re-check after a power cycle when the Keychron is used again.
- **Finding 3:** the ULT FIELD 3 in pairing mode was never found by the phone's inquiry (only its
  "LE-ULT FIELD 3" companion advertisement). It was paired by paging its known classic address:
  `l2ping` loop until the link is up (holds the ACL so bluetoothd creates the device), then `pair`.
  `hcitool cc` alone drops the link before bluetoothd registers the device. bluetoothd has no
  `ConnectDevice` (needs `-E`). Inquiry finds other classic devices fine, so likely speaker-side.
- 0028's wedge path is still unchecked on hardware (no wedge in A or B).

**2026-12-18 ~13:27-13:45 phone time (UTC; host 14:27-14:45 CET) (hardware, v21): Task 5 session A finished.**
- Log `build/hw/bt-20261218-v21/` (gitignored); phone btmon capture `/root/btmon-v21.snoop` on the
  live root (`systemd-run --unit=btmon-cap btmon -w ...` at boot). Battery 100 % at boot.
- **No wedge** in this session (LE GATT, BR/EDR OBEX + PAN, LE connects interleaved). End snap:
  `hci0` UP RUNNING, HCI errors 0, UART2 fe/pe/brk 0, ~3 MB TX. So 0028's wedge path
  (`modprobe -r` returns, re-probe recovers) is **still unchecked on hardware**.
- **GATT read: pass.** Host `bt-peer.py gatt` + `agent`; phone `gatttool -t public -b <host>
  --char-read --uuid=6e390002-...` -> `n9-gatt-ok`. LE only, no pairing needed.
- **The host had lost its half of the bond** (host `Paired: no`, phone still bonded; cause not in
  the host journal, maybe removed in KDE). Symptom: phone sends its link key, host asks for SSP,
  auth failure 0x05, obexd "Connection refused". Fix: `bluetoothctl remove` on both sides,
  phone `pairable on`, `pair`, `trust`: bonded both sides.
- **OBEX phone->host: pass.** Phone as `n9`: `runuser -u n9 -- env XDG_RUNTIME_DIR=/run/user/1000
  DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus bt-obex -p <host> <file>`; owner clicked
  Accept in KDE; 3 MB lands in `~/Downloads`, sha256 matches. (bt-obex prints two harmless
  GLib-CRITICAL ref-count lines at exit.)
- **PAN: pass.** Owner ran `sudo host/bt-peer.py nap`. The phone first said "Network service is
  not supported" (its SDP cache of the host predates NAP): `bluetoothctl connect <host>` refreshes
  it. Then `bt-network -c <host> nap`, `bnep0` up, `ping -I bnep0` 20/20, RTT 13-63 ms.
  **Ping with `-I bnep0`**: without it, 10.77.0.1 answers over USB (the host owns it) and a broken
  PAN looks like a pass (happened once).
- **HoG: not done (harness).** The phone's LE SMP failed with "Numeric comparison failed" sent by
  the phone itself: one-shot `bluetoothctl` leaves no agent, and `bt-agent` asks yes/no on stdin
  (EOF = no). `yes yes | bt-agent -c NoInputNoOutput` (unit `bt-agent-yes`) answers, but then
  `bluetoothctl connect` picked BR/EDR (the dual-mode host is BR/EDR-bonded), so no HoG input
  device. Next try: a real LE device in session B, or connect LE explicitly (pair LE right after
  `scan le` with the agent running, or remove the device and `ConnectDevice` with
  `AddressType public`).

**2026-12-17 23:12-23:42 (hardware, v20): Bluetooth Task 5 session A (host peer), partly done.**
- Log `build/hw/bt-20261217-t5/` (gitignored). 26 min, battery 98 % (charging). Ledger has the detail.
- **Bond fixed:** v19's pairing was non-bonding because the phone's adapter was not bondable
  (`Pairable: no`: the kernel then forces a no-bonding auth requirement). `bluetoothctl pairable on`
  before `pair`: link key stored on both sides, `Bonded: yes` across a reconnect.
- **Pass:** RFCOMM echo; OBEX host->phone 3 MB, sha256 match, ~105 KB/s, 0 errors; LE scan finds
  `n9-peer`, LE connect and service discovery. fe/pe 0 through all of these.
- **obexd on the phone registered no servers** (peer: "Unable to find service record"): a BlueZ 5.82
  startup race. Server profiles register only from the `org.bluez` name watch, and Debian's
  Evolution phonebook lookup at plugin init lets the watch fire before the servers exist (fixed
  in BlueZ master). Fix: rootfs drop-in `etc/systemd/user/obex.service.d/n9-no-phonebook.conf`
  (`obexd -P pbap,irmc`), also applied to the live root.
- `host/bt-peer.py`: 3 bugs fixed (rfcomm crash on reset, `add_signal_receiver` TypeError,
  obex-agent crash when the desktop's agent (KDE bluedevil) already holds obexd).
- **Not done:** OBEX phone->host (the owner clicks Accept in KDE), PAN (owner runs
  `sudo host/bt-peer.py nap`), GATT read (LE pairing prompts + `bluetoothctl connect` picks BR/EDR
  for the dual-mode PC; use `gatttool -t public -b <host> --char-read --uuid=...` with
  `bt-peer.py agent` running), HoG, all of session B.
- **Chip wedge, twice:** after LE scan/connect to the dual-mode PC, BR/EDR `Create Connection`
  (0x0405) times out, UART2 `brk` +1, then RX goes silent (rx counter frozen, TX growing). Power
  off fails (its commands time out). The 1st time a re-probe recovered. The 2nd time `modprobe -r
  hci_nokia` hung in D state: `nokia_dequeue()` calls `serdev_device_wait_until_sent(serdev, 0)`,
  which waits forever when CTS never rises (stack in `rmmod-hang.log`); poweroff then took ~3.5 min.
  Trigger not pinned down yet (no btmon capture of a wedge).

**2026-12-17 23:04-23:08 (hardware, v20): the RX fix works.**
- Log `build/hw/bt-20261217-v20/` (gitignored). ~4 min, `systemctl poweroff`, battery 95 %.
- Runtime PM `auto`, two inquiry scans: 5 and 4 devices; fe/pe/brk 0 throughout (v19 started
  at fe 4 from boot), 0 reassembly, 0 malformed, hci errors 0. **Pass.**
- v19's `hci_nokia.ko` (8250 fix 0026 only, old runtime PM), one scan: fe +7, pe +5,
  8 reassembly errors, 1 device, stuck `Discovering: yes`. **0027 is the cure**; 0026 alone is
  not enough (kept: the MCR/EFR order is still wrong without it). Reload note: `modprobe -r
  hci_nokia` also drops `hci_uart`, so `modprobe hci_uart` before an `insmod`.
- v20 module back, runtime PM `auto`: ACL connect to the PC, 3 power cycles (off 141-304 ms,
  on 251-278 ms), 0 new errors.
- **The v19 pairing did not last**: `Paired: no`, `Bonded: no`, `auth failed 0x0e` at
  disconnect, so no profiles. Task 5 starts with a re-pair and finding out why no link key was
  stored.

**2026-12-17 22:44-22:58 (hardware, v18 image, v19 modules): Bluetooth bring-up (BT plan Task 4).**
- Log `build/hw/bt-20261217-v19/` (gitignored). 14 min, `systemctl poweroff`, battery 94 %.
- **v18 failed:** `hci0` DOWN, `0x201c` still failed. On 7.4 `HCI_QUIRK_BROKEN_LE_STATES` only
  stops the core *using* `le_states`; `hci_init2_sync()` still sends the command and aborts on
  its failure. New core patch **0024** `Bluetooth: hci_sync: Don't fail init on broken LE Read
  Supported States`: with the quirk, a failed reply is ignored (warning). Not "skip the command"
  as the reference port does: that would zero `le_states` on btusb/QCA quirk users whose command
  succeeds (`is_advertising_allowed()` reads it without the quirk). 0025 = the quirk (message
  fixed), LOCAL = 0026. Tested by reloading `bluetooth.ko` on the running v18 (BT=m; only it
  changed): `hci0` UP RUNNING, `btmgmt` powered br/edr le, the LE file loaded.
- **UART2 counters:** on 7.4 `/proc/tty/driver/serial_8250` (fe/pe/oe/brk printed only when
  nonzero); `bt-test.sh snap` reads it. Baseline: none, hciconfig errors 0.
- **Mainline already runs at 3.69 Mbaud** (`MAX_BAUD_RATE 3692300`), not slower as the plan
  assumed.
- **RX garbled during inquiry** (Review Focus 3): with runtime PM `auto`, a scan found 0 devices,
  fe 4->16, pe 2->10, brk 1->2, 7x `Frame reassembly failed (-84)`, `Malformed HCI Event: 0x22`,
  and the controller then wedged (`Inquiry Cancel` timeout, `power off` failed) until a
  re-probe. With `serial0-0/power/control` = `on`: 5 devices, **0 new errors**; reproduced both
  ways. Cause: `nokia_bluetooth_runtime_resume/suspend` toggle *flow control* (a termios change:
  OMAP3 clears the RX FIFO, EFR access) each time the chip raises/lowers host-wakeup, i.e. while
  it sends. Not DMA (unchanged between the two runs). The spec's Stage 2 row "RTS-only toggling
  while the chip may send" is pulled into Stage 1; the H4 resync row (a lost event wedges the
  controller) is the next candidate.
- With `power/control=on` as a workaround: **Goal 1 passed** (scan, pair, trust, connect to the
  PC; the PC offered A2DP/HFP; `Bonded: no` to look at). **Review Focus 1/4 passed**: 10 power
  cycles, every power off 494-964 ms, all scanning after; 5 rfkill cycles and a re-probe
  powered and scanning; no new errors. **Review Focus 2 passed**: without `ti1273_le.bin` the
  error names it (-2), no fallback, `power on` fails in 315 ms; restored + re-probe = powered.
- `host/bt-peer.py`: agent, gatt, hog, rfcomm checked as user, nap by the owner under sudo;
  BlueZ accepts the HoG service. Host obexd needs Arch's `bluez-obex` (not installed yet).

**2026-12-17 22:16-22:23 (hardware, v17 into Debian): Bluetooth baseline (BT plan Task 2).**
- Log `build/hw/bt-20261217-2215/` (gitignored: holds the BD address). About 7 min on v17,
  `systemctl poweroff` at 22:23.
- Live NFS root updated in place (Task 1's packages via apt, user `n9`, `/etc/locale.conf`,
  WirePlumber no-seat conf, linger): `systemctl --user is-active pipewire wireplumber` as `n9`
  = active, active. The `/etc/default/locale` pam_env warning is gone (only before the update).
- **Chip: `Negotiation received: baud=417:clk=38400:manu=49:vers=209` = ver_id 0xd1** (the LE
  part, as the reference port's N9). On 7.4 `hci_nokia` is its own module: reload with
  `modprobe -r hci_nokia; modprobe hci_nokia dyndbg=+p` (`hci_uart` alone is "in use").
- Plain `nokia/ti1273.bin`: download completes, then `Opcode 0x0c03 failed: -110` (HCI Reset
  never answered). LE file under the plain name: reset answers, then
  `unexpected cc 0x201c length: 5 < 9` / `Opcode 0x201c failed: -38` (LE Read Supported States
  short). Both as the reference port found: Task 3's two patches are needed.
- **`/proc/tty/driver/serial` does not exist on v17** (ENOENT), so `bt-test.sh snap` has no
  fe/pe/oe line yet; to check at the start of Task 4 (`/proc/tty/drivers`), then fix the snap.
- Earlier rootfs tarballs packed every file as root:root (fixed in `build-rootfs.sh`); the live
  root keeps those flattened owners until the next `FORCE=1` install.

**2026-12-17 21:01-21:09 (hardware, v17 into Debian): USB charging works (Task 4 passed).**
- Log `build/hw/charge-test-20261217-2102/`. `bq24153-0` "Charging", mode `auto (host)`;
  battery +355..366 mA for 5 min, 4.019 -> 4.104 V, 28.1 -> 30.5 degC. Registers steady:
  1 = 0x48 (500 mA in, TE, CE, HZ off), 2 = 0x8e (4.20 V), 4 = 0x99 (650/100 mA; bit 7 reads 1),
  5 = 0x04 (LOW_CHG 0), 6 = 0x47 locked (logged). Unplug: path open 5.1 s after the gadget
  disconnect; replug: closed and charging again (+352 mA).
- Open: the OCV capacity read 75 % at the start (55 % at the end of v16): a Harmattan charge in
  between, or the estimate reads high under charge current. Not blocking.
- Not done: a charge to full (termination at 100 mA) - **only when the owner asks**; safety
  rule 2 (RAM-boot only, stock kernel flashed) unchanged.
- ~8 min on v17, `systemctl poweroff` at 21:09:43. Journal errors: all known (BT firmware,
  `/etc/default/locale`, mtdoops without a device, ti-sysc -16 on GPTIMER1, st-accel IRQ
  note on the broken accelerometer).
- Plan ledger: Tasks 1-4 complete; Task 5 = this handoff. Bluetooth gets its own design/plan.

**2026-12-17 ~21:30 (no hardware): v17 built, the bq24153 charger (Task 4 code).**
- Patches 0018 CURRENT_MAX in uA (bq2415x reads uA; isp1704 reports uA, so the N900 keeps its
  limits; N900 untested here), 0019 safety register 6 written first at probe (warns when
  locked: expected on the N9, NOLO left 0x47 = 4.34 V / 950 mA), 0020 LOW_CHG cleared at
  defaults and every tick, 0021 VOREG re-asserted every tick (timer error path if it fails),
  0022 DT `bq24153: charger@6b` (500 mA in, 4.20 V, 650 mA, 100 mA term, 68 mOhm, follows
  `&twl_bcc`; gauge `power-supplies`). LOCAL OneNAND is now 0023. `CHARGER_BQ2415X=y`.
- **Correction to the v16 entry:** mainline bq2415x *does* clear HZ_MODE: `bq2415x_reset_chip()`
  writes control 0x30 at probe. No HZ patch; the hardware check confirms reg 1 bit 1 = 0.
- Build clean, W=1 clean, `dtbs_check W=1` nothing for the new nodes, checkpatch only the usual
  items (strict-only CHECKs follow the file's style). Images `build/zImage-n9-v17`,
  `-v17-rescue`; modules in `/srv/n9-rootfs`.
- Hardware check: **passed** 21:01-21:09 (entry above). To repeat it: `scripts/charge-test.sh`
  (~5 min, reads only), owner unplugs ~15 s, `scripts/charge-test.sh after`.

**2026-12-17 20:46-20:51 (hardware, v16 into Debian): the BCC driver works; the phone does not charge yet.**
- Log `build/hw/bcc-test-20261217-2047/`. About 5 min on v16; `systemctl poweroff` at 20:51:38,
  battery 55 %.
- Passed: probe with the cable in closes the path (3.76 s, `online` 1, CTRL2 0x03); unbinding
  the gauge (`1-0055`) logs "no fuel gauge (-19)" and opens it within 5 s (CTRL2 0x01); rebind
  closes it; unplug opened it 6.2 s after the gadget disconnect (dmesg 239.5 -> 245.8 s), replug
  closed it 3.7 s after reconnect. SSH stayed up. Use dmesg times: the journal stamps are late
  while the NFS root is frozen.
- **Failed: no charging.** bq24153 reg 0 = 0x00 (ready), gauge -160 mA. Its reg 1 = 0x3a has
  **HZ_MODE (bit 1) set**, left by Harmattan/NOLO, so it draws nothing. VBUS does reach it (reg 0
  went 0x02 "no input" -> 0x00 when the path closed). Also reg 2 = 0xa4 = **VOREG 4.32 V**
  (reg 6 = 0x47, 4.34 V ceiling); the BCC guard stops at 4.30 V meanwhile.
- Ruling (ledger): Task 3 complete; the charging check moves to Task 4.
- Task 4 then: re-assert VOREG 4.20 V, the mA/µA CURRENT_MAX fix. (HZ: see the v17 entry,
  the driver's probe reset already clears it.)

**2026-12-17 ~18:05 (no hardware): v16 built, the TWL5031 BCC driver (Task 3).**
- Patches 0014 binding, 0015 `TWL5031_MODULE_BCC` (= the existing `TWL4030_MODULE_PRECHARGE`,
  slave 0x4a base 0xaa), 0016 driver `twl5031_bcc`, 0017 N9 DT node; LOCAL OneNAND is now 0018.
  `n9.config`: `CHARGER_TWL5031_BCC=y`, HDQ off (removes the dead `bq27000-battery`).
- How it works: every 5 s it reads BCC_STS. With VBUS and a battery present and the gauge at
  0-45 degC and <= 4.30 V, it sets CTRL2 `CHGMODE_SW|SW_USBCHRG_EN` and kicks CTRL1 bit 1.
  Otherwise it opens the switch, and resumes 2 degC / 100 mV inside. Two STS misses in a row =
  cable removed. Supply `twl5031-bcc-usb`: `online` and `current_max` (500000) report the
  closed path.
- Plan deviations (rulings in the ledger): **no USB PHY notifier** (mainline
  `phy-twl4030-usb` never calls it), so it polls; no FSM charger detection (it would drive D+/D-
  under our gadget link; NOLO already leaves CTRL2 = 0x03).
- For Task 4: bq2415x reads CURRENT_MAX as mA (500/1800 thresholds), but the ABI is µA, so it
  would take our 500000 as a dedicated charger. Fix bq2415x's units there.
- Build clean, W=1 clean, `dt_binding_check` clean, `dtbs_check` nothing new, checkpatch only
  the usual items. Images `build/zImage-n9-v16`, `-v16-rescue`; modules in `/srv/n9-rootfs`.
- **Hardware check next:** boot v16 (`build/reference/wait-nolo.sh build/zImage-n9-v16`),
  then `scripts/bcc-test.sh`. It reads only, except that it unbinds and rebinds the gauge.
  Then the owner unplugs USB for ~15 s and replugs it, and `scripts/bcc-test.sh after` shows the
  journal. Pass: probe closes the path (`online` 1, CTRL2 bit 1), charging continues past 60 s
  (charger reg 0 STAT = 01), unbind opens it within 5 s with a warning, rebind closes it, and
  unplug is noticed within 10 s.

**2026-12-17 17:48-17:53 (hardware, v15 into Debian): the gauge works (Task 2 step 4 passed).**
- The cold-flash loop is gone. The owner thinks the battery was too low: the boot ROM falls back to
  flashing mode (`0421:0106`) and never reaches NOLO. After a Harmattan charge, NOLO came up normally.
  `scripts/boot.sh` exits if 0xFFFF grabs Harmattan's storage mode (`0421:0518`), and its
  "Booted" line prints regardless. `build/reference/wait-nolo.sh` acts only on `0421:0105`, so
  use that. Sequence: start the waiter, power off in Harmattan, replug USB.
- `bq27521-0`: voltage 3.825 V, current -193 mA, temperature 29.2 C, capacity 58 %, status
  Discharging, present 1. A later read: sysfs 3.803 V = raw `0x0c` 0x0edb (3803 mV), 56 %.
  `temp` 292 is in range.
- The first probe used Harmattan's bus numbers. Mainline's are i2c-0 = TWL, **i2c-1 = gauge and
  charger**, i2c-2 = sensors. Fixed in `scripts/battery-probe.sh`. Raw reads on the right buses
  (`build/hw/charging-probe-20261217-1750/probe-buses-fixed.log`):
  - i2c-1: 0x55 UU (our driver), 0x6b bq24153 (no driver), **0x60 answers** and has no DT node
    (unknown, look at it later).
  - bq24153 regs 0-6: `02 3a a4 91 a8 0c 47`. Reg 0 fault 010 = sleep mode (no input, as
    expected while the BCC switch is open). Reg 3 0x91 = TI part ID.
  - TWL BCC 0xaa-0xae: `04 03 35 60 01`.
- A second, stale `bq27000-battery` supply (present=0, every read ENODEV) comes from
  omap2plus's HDQ/W1 bq27000. Turn it off in `n9.config` with v16.
- Landscape console: the owner confirmed it reads upright on v15 (`fbcon=rotate:1`).
- About 4 min on v15. Powered off with `systemctl poweroff` at 17:53:43. Journal errors: only
  known items (OneNAND lock spam, BT firmware, `/etc/default/locale`).
- Next: Task 3 (TWL5031 BCC driver, v16).

**2026-12-17 evening: battery plan started (start here).**
- Execution: **inline**, chosen by the owner. Work branch `n9-battery-charging` (project repo);
  kernel commits on `external/linux` branch `n9`. Ledger with rulings:
  `.superpowers/sdd/2026-12-17-n9-battery-charging/progress.md` (gitignored).
- Task 1 code: `i2c-tools` added to `scripts/build-rootfs.sh` (the live NFS root isn't rebuilt;
  `scripts/battery-probe.sh` installs it over NAT). **Ruling:** the Task 1 read-only probe is
  merged into the v15 boot (saves a session; the new gauge driver only reads).
- Task 2 code done: 0012 `bq27xxx` capacity from the monitored battery's OCV table (gauges with
  no SOC register; OCV = V - I*R_int), 0013 N9 DT battery (BV-5JW 1450 mAh, generic 4.2 V
  table, 200 mOhm) + `bq27521` at i2c-2 0x55. LOCAL OneNAND is now **0014**. Gauge built in.
  Build clean, checkpatch only the usual items, `dtbs_check W=1` nothing new. Images
  `build/zImage-n9-v15`, `-v15-rescue`; modules installed in `/srv/n9-rootfs`.
- **Hardware check pending:** `scripts/boot.sh build/zImage-n9-v15`, then
  `scripts/battery-probe.sh` (reads only; log in `build/hw/charging-probe-*`). Pass per the
  plan's Task 2 step 4 + the owner checks the landscape console.
- **First try failed to reach NOLO:** the phone kept coming up in boot-ROM cold-flash mode
  (`0421:0106`); 0xFFFF caught it 29 times, sent only the "OMAP memory boot" message (no
  writes), NOLO (`0421:0105`) never appeared. Cause unknown (the owner is looking at it); log
  `build/hw/v15-boot-*.log`.
- **Second try (17:36-17:38) the same:** 19 cold-flash catches, once `usb_set_altinterface
  failed: Numerical result out of range`, no NOLO. Waiter stopped at 17:38; the phone was still
  showing `0421:0106` on USB. **Start of next session:** the owner gets the phone back to a
  normal state (fully off, Harmattan boots); then try the waiter started only *after* the phone
  is fully off, plugged in once. Untested idea: 0xFFFF answering the ROM on every power-up may
  keep it looping; if so, stop the waiter and see whether the phone reaches NOLO/Harmattan alone.
  Last Harmattan charge: just before 17:31.

**2026-12-17 ~17:10–17:40: landscape console, then battery/charging designed.**
- v14-rescue booted 17:15 (~65 s on v14, powered off 17:16:53 with `poweroff -f`).
  `rotate_all=1` read upright to the owner. Committed in `kernel/n9.config` (not yet built: the
  next build is v15).
- **Battery and charging hardware (corrects the Next steps' old "bq27200"):** bq24153 charger at
  i2c-2 0x6b, **bq27521** gauge at i2c-2 0x55, and the TWL5031 **BCC** (TWL slave 2 = i2c-1 0x4a,
  base 0xAA): a switch between VBUS and the charger, plus a watchdog that must be kicked (CTRL1
  bit 1, self-clearing) every ~5-10 s or it raises the charger's CD pin 10-20 s later. In
  Harmattan the closed BME daemon drives all three from user space over i2c-dev, which is why
  Harmattan's I2C device list (survey) shows neither chip. NOLO locks the charger's safety
  register at 4.20 V / 950 mA. Mainline: `bq2415x_charger` and `bq27xxx` (`ti,bq27521`: voltage,
  current, temperature only, no state of charge); nothing for the BCC.
- Stock kernel: `backups/.../onenand/mtd2-kernel.nanddump` holds OOB (4096 + 128 per page);
  strip it, then the LZO payload at offset 9968 decompresses with `lzop -dc`. It has
  `twl5031_bcc`, `twl5031_chgdet` and `twl4030_madc` built in.
- **Design:** `docs/superpowers/specs/2026-12-17-n9-battery-charging-design.md`.
  **Plan (5 tasks, next session starts at Task 1):**
  `docs/superpowers/plans/2026-12-17-n9-battery-charging.md`. Execution method not chosen yet:
  ask the owner (recommended: inline, one task at a time, since each ends in a short hardware
  session with the owner).
- Reference sources (gitignored): `external/ref/charging/` (Nokia's `twl5031-bcc.c`, the Leste
  patches 0004, 0021, 0022, 0029-0040, 0056, 0060, and the n950-battery-rescue README with the
  BME-traced register values). Upstream sources: github.com/smatkovi/n950-maemo-leste,
  github.com/smatkovi/n950-battery-rescue, nemomobile/kernel-adaptation-n950-n9.
- The Leste repo also has N9 patches worth a look later: 0060 (N9 SDIO WLAN + pyrenees DT),
  0061 (pyrenees panel), 0063 (L2 re-enable), 0021 (TWL5031 watchdog keeps running).

**2026-12-17 ~16:39–16:41 (hardware, v14 into Debian): the console display is done.** NFS root,
`running` with 0 failed units at 41 s (kernel 7.4 s + userspace 33.7 s), eMMC read-only, panel
up at 4.25 s, 0 WARNs/timeouts/ACK errors; `consoleblank=60` blanked it (`fb0/blank` = 1 at
67 s). The owner saw the console come up early. Journal errors: only known items, plus the
missing `/etc/default/locale` (below). Logs: `build/hw/v14-debian-20261217-163909/`. Powered off
with `systemctl poweroff` at 16:40:47 (~1.7 min on v14).

**2026-12-17 ~16:29–16:31 (hardware, v14-rescue): the display comes up at boot.** NOLO's
disclaimer was replaced by the console text and the boot logo (owner). `panel revision fe.91.96`
at 4.26 s, fbcon on fb0 (60x53) at 4.29 s, the DSI encoder bound by itself (`devices_deferred`
empty), 0 WARNs, 0 vblank/Framedone timeouts, 0 ACK errors through 50 s; backlight 255,
`bl_power` 0. `fb0/blank` reads 4 at boot: fbdev's initial value for drivers with an `fb_blank`
hook (`register_framebuffer()`), not updated by DRM's first modeset; harmless. The display test
was skipped (blank/unblank code unchanged since v13). Log: `build/hw/v14-rescue-20261217-163005/`.
Powered off (`poweroff -f`) after ~85 s.

**2026-12-17 ~16:20 (no hardware): v14 built, display built in** (`build/zImage-n9-v14`,
`build/zImage-n9-v14-rescue`; patches unchanged since v13). `n9.config`: `DRM`, `DRM_OMAP`,
`DRM_PANEL_DSI_CM` = y, `modprobe.blacklist=omapdrm` removed from `CONFIG_CMDLINE`. The DSI
encoder defers until the panel driver binds (`omapdss_device_init_output()` →
`drm_of_find_panel_or_bridge()`); built in, the deferred-probe retry at `late_initcall` should
bind it with no kick (confirmed on hardware, above). `/srv/n9-rootfs` now holds v14's modules (new
`scripts/build-rootfs.sh modules`: replaces only the modules; omapdrm/panel-dsi-cm are in
`modules.builtin`). `scripts/display-test.sh` now checks a built-in display instead of loading
it. The risk is v6's failure mode (a hang in the boot path, watchdog reset, no log): the
timeouts behind it are fixed, so the rescue image was booted first (it passed, above).

**2026-12-17 ~16:12 (hardware, v13-rescue): the bottom rows are black. The display is
complete for portrait use.** Load clean (`panel revision fe.91.96`, 0 WARNs, 0 vblank/Framedone
timeouts, 0 ACK errors, the partial-mode commands accepted). The owner saw the striped band
replaced by black. Unblank was not re-checked on v13 (it runs the same `dsicm_power_on()` as
the first enable). Logs: `build/hw/display-20261217-161257/`. Phone powered off.

**2026-12-17 ~16:10 (no hardware): v13 built** (`build/zImage-n9-v13`,
`build/zImage-n9-v13-rescue`). 0006 now puts the Pyrenees in DCS partial mode for rows 0–853
at every power-on (`SET_PARTIAL_ROWS` 0..853 + `ENTER_PARTIAL_MODE`, after the update window,
before display on, as the reference driver does), which should switch the striped bottom 10
rows off. 0006's message was wrong ("only the first 854 rows are visible behind the glass"):
the owner sees rows 854–863; fixed. Confirmed on hardware (above).

**2026-12-17 ~16:04–16:10 (hardware, v12-rescue): vblank fix confirmed.** 0 WARNs, 0 vblank
or Framedone timeouts, 0 DSI errors across load, 40 console lines (0.12 s in total, was >= 1 s
each), `fb0/blank` = 0 unblank (returned in 0.19 s; the v10 hang is gone), and colour bars
written to fb0 show red/green/blue/white top to bottom (correct). **New:** after unblank a strip
of about 1% at the bottom (portrait) is glitched: the panel's 10 hidden rows 854–863 showing
stale GRAM, since we never enter DCS partial mode (the reference driver does,
`partial_start`/`partial_rows`, `MIPI_DCS_SET_PARTIAL_ROWS` + `ENTER_PARTIAL_MODE`). Notes:
a tty write does not unblank a `consoleblank`ed console; unbinding fbcon is not needed for the
bars if the panel is unblanked right before. `poweroff -f` hung the SSH session (phone did
power off). Logs: `build/hw/display-20261217-160408/`. Phone powered off.

**2026-12-17 ~16:05 (no hardware): v12 built** (then booted, above) (`build/zImage-n9-v12`,
`build/zImage-n9-v12-rescue`). New **0011** fixes the 1 s vblank-wait WARN: the fbdev damage
worker (upstream `d8c4bddcd8bc`, 2025) waits for a vblank whenever `drm_crtc_vblank_get()`
succeeds, and `omap_irq_enable_vblank()` succeeded for the manually updated (command-mode) CRTC
too, whose LCD VSYNC interrupt never fires in stall mode. It now returns `-EINVAL` there (as the
core does for a CRTC without an `enable_vblank` hook), so `vblank_get` fails and nobody waits;
page-flip events still come from FRAMEDONE. Upstream `06c2b8d7ea2` (in rc7) fixed only the
fbdev-not-on-CRTC-0 case. The debug switch (old 0012) is dropped; the OneNAND LOCAL patch is
now 0012. `scripts/display-test.sh` is rewritten for the v12 session (see the next steps).

**2026-12-17 ~16:05 (hardware, v11-rescue): THE DISPLAY WORKS.** The owner saw the console text
and the red/green/blue blocks, in portrait (480x854, as expected: no rotation yet). Panel enable
clean (`panel revision fe.91.96`, no ACK errors), brightness 255, 0 Framedone timeouts.
`consoleblank=60` then blanked it through the real panel disable path (no "Skipping disable").
Remaining: the 1 s vblank-wait WARN on every fbcon update (with `dmesg -n 8` their traces
flood the console; leave the loglevel alone next time). Logs: `build/hw/display-20261217-155248/`. Phone powered off.

**2026-12-17 ~16:00 (hardware, v10-rescue): FRAMEDONE works.** The FIFO-threshold fix (0009) is
confirmed: every frame completes (~12–20 ms). The screen stayed black for two more reasons, both
fixed in **v11** (`build/zImage-n9-v11`, `-v11-rescue`, built, not booted): 0008's early first
frame broke the panel's enable, and the DSI backlight starts at brightness 0. See
[v10 results](#2026-12-17-v10-on-hardware-framedone-works-screen-black).

**2026-12-17 evening (no hardware):** the omapfb vs omapdrm comparison found one register
difference in the DISPC → DSI path: the OMAP3 DSI FIFO-bug thresholds, which omapdrm never
applies. Fixed in patch 0009, in **v10** (`build/zImage-n9-v10`, `build/zImage-n9-v10-rescue`,
built, not booted). See [the comparison](#2026-12-17-omapfb-vs-omapdrm-comparison-fifo-thresholds).

Last session: 2026-12-17 ~16:15–16:41: v14 built, then v14-rescue and v14 Debian on the phone
(display built in, both passed). Earlier on 2026-12-17: v9–v13 display sessions (sections
above and below). Before that: 2026-12-16, ended 23:16. Git repo, branch `main`.

**2026-12-17 afternoon (hardware):** v9 booted; FRAMEDONE still never arrives with any
`n9_cm_preframe` value (0–3), so suspects 2 and 3 are ruled out. The transfer is stuck between
DISPC and the DSI video port. See [v9 results](#2026-12-17-v9-on-hardware-all-preframe-values-fail).

**2026-12-17 (no hardware):** three causes for the FRAMEDONE timeouts found in the source, a fix
for the first and run-time switches for the other two in **v9** (`build/zImage-n9-v9`,
`build/zImage-n9-v9-rescue`, built, not booted), and `scripts/display-test.sh` runs the whole test
in one short session. The NFS root now has v9's modules (the stale-modules item below is done).
See [2026-12-17 findings](#2026-12-17-findings-off-the-phone).

**Phase 2 display: done for console use (v14)** (omapdrm + `panel-dsi-cm` `nokia,pyrenees`,
patches 0005–0011, built in): comes up at every boot (rescue and Debian), fbcon in portrait,
correct colours, no vblank WARN, blank and unblank work, the 10 extra rows switched off. Open
(not blockers): landscape for a UI (DRM rotation; the console is landscape from v15), TE,
the reference driver's ULPS/L3-hold/low-power handling (with suspend, Phase 3), upstreaming. History: [display status](#phase-2-display-panel-answers-frame-updates-fail-2026-12-16)
and the 2026-12-17 sections below it.
The last image that reached Debian is v14. `/srv/n9-rootfs` holds v14's modules (2026-12-17); after
each kernel rebuild run `scripts/build-rootfs.sh modules` before a Debian boot.

**Phase 1b is done: Debian 13 armhf runs on the N9 over NFS (milestone 1 reached).**
`build/zImage-n9-v4` booted at 22:31 with a power cycle, mounted `192.168.2.14:/srv/n9-rootfs` at 6 s,
switched to systemd and reached `running` with no failed units 40 s after the kernel started.
SSH works, `apt update` works through host NAT, NTP synced the clock, and every eMMC device stayed
read-only. Details are in the [Phase 1b status](#phase-1b-status-done-on-hardware-2026-12-16).

Phase 1a, for reference: **mainline 7.4-rc7 runs on the N9.** `build/zImage-n9-v2` RAM-booted through
NOLO, reached the rescue initramfs over USB ECM, and passed the Phase 1a exit checks: SSH as root,
`uname -r` = `7.4.0-rc7-n9+`, eMMC visible and read-only, L2 cache on, both watchdogs fed through
the uptime test (up 1:01, no reset, SSH answered every minute), and stock Harmattan still boots afterwards. Start with the [next steps](#next-steps).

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
| Exit checks | multi-user (`running`, 0 failed): ✅. SSH: ✅. `apt update` through NAT: ✅ (643 kB/s; 0 upgrades pending). Journal: no N9-basics errors; the known items are below. Watchdog handover: v4 ran ~22 min and v5 ~6 min in Debian with no reset (`build/hw/07-uptime-debian.log`). **The 1 h Debian uptime test was stopped at 6 min on purpose** (OLED burn-in worry, see [Phone](#phone)); the watchdog path is the same busybox applet that passed 1 h in Phase 1a, so it is deferred, not failed. |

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

### Phase 2 display: panel answers, frame updates fail (2026-12-16)

The screen shows NOLO's "device modified" disclaimer for the whole mainline session (burn-in risk).
First step towards omapdrm + panel-dsi-cm:

- Patches 0005–0007 (before the LOCAL patches, now 0011–0012): dt-binding `nokia,pyrenees`; a
  `pyrenees_data` entry in DRM `panel-dsi-cm` (480x**854**, 48x87 mm, no TE yet); the N9 display
  in `omap3-n9.dts` (as the N950's, lanes `<2 3 4 5 0 1>` and the pyrenees compatible, both from
  the reference port, which drives the panel with a heavily patched omapfb instead).
  `dtbs_check`: only `ti,omap3-venc` has no schema, which the N950 shows too. `dt_binding_check`
  is clean. checkpatch: only the usual Signed-off-by and trailer-casing items.
- `n9.config`: `DRM`, `DRM_OMAP`, `DRM_PANEL_DSI_CM`, fbdev emulation and fbcon, all built in
  (the rescue initramfs has no modules). `consoleblank=60` in `CONFIG_CMDLINE`: the console
  turns the panel off after 60 s idle.
- **Hardware results (23:00–23:15):**
  - **v6** (all built in): the disclaimer blinked to black (panel reset), then no USB, then a
    reset into Harmattan. **v7** (display as modules, `modprobe.blacklist=omapdrm`, NFS root):
    also reset before Debian wrote its journal, probably udev loading v5's stale modules
    from the NFS root. Neither left a log (reset from 7.4 boots Harmattan, pstore lost).
  - **v8** = v7 without `n9.nfsroot=` (`build/zImage-n9-v8-rescue`, rescue only): stable. Modules
    copied in over SSH, `netconsole` to the host (`ncat -u -l -k 6666`; interface `usb0`),
    then `modprobe omapdrm` + `panel-dsi-cm` by hand. Log: `build/hw/10-netconsole-v8.log`.
  - The DSI encoder first sat in `devices_deferred` (no reason shown); writing it to
    `/sys/bus/platform/drivers_probe` bound it.
  - **The panel answers over DSI: `panel revision fe.91.96`** (stock's ID). Supplies, reset,
    lane order and LP commands are right.
  - **Frame updates fail:** a WARN in `drm_atomic_helper_commit_hw_done` at the first fbcon
    commit, then `vblank wait timed out`, `flip_done timed out` (10 s each) and
    `omapdss_dsi: Framedone not received for 250ms!` on every update. Built in, these
    10 s waits sit in the boot path, which is why v6 never reached userspace and the
    watchdog reset it.
  - Regulator cleanup at 34 s turns off the unused `vpll2` and `vmmc2` (DSI PHY, panel) while
    NOLO's picture is still up; the drivers enable them again at probe.
  - What the screen showed after the panel driver loaded was not noticed (owner). Watch it
    next time: black, garbage, a stripe, or still the disclaimer tells HS-side vs DISPC-side.
  - Debug state: `build/hw/10-v8-dss-debug.txt`. `poweroff` from rescue took ~20 s
    (stuck DRM work); `poweroff -f` finished it.
- **Next:** find why FRAMEDONE never arrives (HS mode or DISPC side; the N950 works upstream
  with the same driver, so compare its DSI clocks/config with ours, check whether
  `te_support`/TE or the 854-row frame matters, and check upstream for OMAP3 DSI command
  mode regressions). Keep the display modular and blacklisted until updates work.
#### 2026-12-17 findings (off the phone)

Code reading of v7.4-rc7 omapdrm against the reference port (`external/rm696_mainline_port`,
whose omapfb drives this panel), and the v8 log. Three suspects, all OMAP3 command-mode paths
that upstream probably hasn't run lately (Droid 4, the main DSI CM user, is OMAP4):

1. **The first frame's event is lost (bug confirmed from log + code; fix in patch 0008, upstream
   candidate, untested on hardware).** The v8 WARN is `drm_atomic_helper.c:2758`,
   `WARN_ON(new_crtc_state->event)` (checked). On OMAP3,
   `omap_atomic_commit_tail()` commits planes *before* the modeset enables (fc5cc9678e13, 2017,
   against sync losts). The CRTC isn't enabled yet at `omap_crtc_atomic_flush()`, so for a
   manually updated display no update starts and the event is never armed: that is the WARN in
   `drm_atomic_helper_commit_hw_done` (event not consumed) and then every `flip_done timed out`
   (10 s each). 0008 defers the flush + event to `omap_crtc_set_enabled()`. This explains the
   DRM-side timeouts, not necessarily the missing FRAMEDONE.
2. **Hypothesis: no NOP before each frame since `20207f78382`** (2026-08, "avoid sending bta sync all the time
   in writes", tested on video mode only). The update used to send DCS NOP + BTA on VC_CMD; now a
   BTA only. The old comment says updates stop working without something sent between frames.
3. **Hypothesis: no update window per frame.** omapfb's panel-dsi-cm sends DCS column/page address before
   every frame ("XXX no need to send this every frame, but dsi break if not done"); DRM
   panel-dsi-cm sends it once at enable.

Patch **0012 (LOCAL, debug; was 0010; dropped for v12)**: `omapdrm.n9_cm_preframe` (sysfs, read at every update): 0 = BTA
(mainline), bit 0 = NOP+BTA (pre-20207f78382), bit 1 = DCS window + BTA (omapfb), 3 = both.
Config: `OMAP2_DSS_DEBUGFS`, `OMAP2_DSS_COLLECT_IRQ_STATS`, `DYNAMIC_DEBUG` (the v8 dump had no
DSS registers). Set aside by reasoning, not measured (the debugfs dumps should confirm): lane order (the reference port drives pixels with the same
`<2 3 4 5 0 1>`), clocks (pck 24.6 MHz × 1.5 → ~221 MHz DDR on 2 lanes, as the reference's
221.76), and the GO bit (omapfb doesn't set it for manual updates either). Noticed in passing
(upstream, harmless with `te_support = false`): `dsi.c` and `panel-dsi-cm.c` look up GPIO
con_id `"te-gpios"`, i.e. property `te-gpios-gpios`, so the TE GPIO is never found.

**Blanking:** the DRM disable path already powers the panel down (display off, sleep in, then
`vpnl`/`vddi` off). `consoleblank=60` reaches it once commits aren't jammed by suspect 1, and
`display-test.sh` forces it with `fb0/blank` = 4. That's the stopgap; no extra code.

**Next session (~5 min of screen):** `scripts/boot.sh build/zImage-n9-v9-rescue`, then
`scripts/display-test.sh`. It asks what the screen shows at each step, and on any failure still
blanks and powers off. Results go to `build/hw/display-<time>/`. If FRAMEDONE still never comes
with any switch value, read `omapdss-*.txt`: DISPC_IRQSTATUS / DSI_IRQSTATUS / DSI_VC_CTRL(0),
and the DSI PLL/HS clock lines.

#### 2026-12-17: v9 on hardware, all preframe values fail

15:24, `build/zImage-n9-v9-rescue`, steps of `display-test.sh` run by hand over SSH (its `read`
prompts don't work from Claude's shell). Logs: `build/hw/display-20261217-152453/`
(`netconsole.log` is the full kernel log; `omapdss-3-pre{1,2,3}.txt` are register dumps).

- **No FRAMEDONE with `n9_cm_preframe` 0, 1, 2 or 3** (106 timeouts in all). Suspects 2 and 3
  are ruled out. Screen: a short flash of stripes/garbage at panel enable (most likely the panel's
  uninitialised GRAM, not our pixels), then black; nothing visibly changed in the preframe phases
  (owner, not sure). The notification LED blinked.
- **The transfer is stuck in hardware, and nothing reports an error:** `DSI_VC_TE(0)` =
  `8012c56b` (TE_START still set; TE_SIZE 0x12c56b = 1229760 bytes + 427 DCS bytes, i.e.
  2 lines per packet, as programmed), `DISPC_CONTROL` = `00018b09` (LCDENABLE still 1 in stall
  mode: DISPC never finished its frame), DSI IRQ stats: VC0 0 interrupts, no HS_TX_TIMEOUT,
  FIFO, sync-lost or CIO errors; VC1 (LP commands) works. So pixels most likely never move from
  DISPC into the DSI video port, and once wedged every later update fails.
- **Clocks were measured, and they match the reference:** DISPC fclk/lck 147.84 MHz,
  **pck 49.28 MHz** (div 3; the earlier "24.6 MHz" was the panel mode clock, not pck; the
  reference also ran 49.28 MHz before it moved to 36.96 MHz for Xv), DDR 221.76 MHz, TxByteClkHS
  55.44 MHz, LP 9.24 MHz. Other registers: `DSI_CTRL` 0108609f, `DSI_VC_CTRL(0)` 20810383,
  `DISPC_CONFIG` 00010204, `DISPC_DIVISOR` 00010003, `DSS_CONTROL` 0000001b.
- **Side effect of 0008 (needs fixing before upstream):** the first frame now starts at CRTC
  enable (28.41 s), *before* the panel driver has initialised the panel (revision read 28.85 s);
  afterwards `Failed to set dsi_if_enable to 0`. Not the root cause (v8, without 0008, failed
  the same way), but the first update must wait for the bridge/panel enable.
- **Crash:** reading omapdss debugfs (`dsi1_clks`, `dsi_dump_dsi_clocks` → `dsi_runtime_get`)
  after `fb0/blank` = 4 took a data abort in `_wait_softreset_complete` (DSI hwmod enable) and
  reset the phone (it came up as `0421:0106`, then powered off). The blank itself hung > 30 s,
  so whether the panel really went dark is unconfirmed. Don't dump debugfs after blanking.
- `boot.sh` bug: started while Harmattan was up in mass-storage mode (`0421:0518`), 0xFFFF tried
  `/dev/sda` (permission denied, nothing written), exited 0, and the script printed "Booted".
  Power the phone off before starting the waiter; `boot.sh` should check the exit/USB state.

**Next (off the phone):** compare register by register how omapfb (reference port, works with
this panel) and omapdrm program the DISPC → DSI video-port path for command mode: `DSI_CTRL`
(VP polarities, data width, line buffer, VP_CLK_RATIO), `DSI_VC_CTRL(0)`, `DISPC_CONFIG`/
`CONTROL` stall mode and the GO/enable order, `DISPC_SIZE_LCD`, `DSI_TIMING*`. A dump from a
working system would settle it: stock Harmattan via `/dev/mem` (needs root with CAP_SYS_RAWIO,
which `devel-su` may lack) or the 6.18 reference kernel's omapfb (RAM boot it, dump
`/sys/kernel/debug/omapdss`).

#### 2026-12-17: omapfb vs omapdrm comparison, FIFO thresholds

Code comparison of the reference port's omapfb (`external/linux_mainline_rm696`) with omapdrm
(v7.4-rc7), against the v9 dumps. **The same in both:** `DSI_CTRL` (every field, incl. VP bus
width 24, VP_CLK_RATIO, TRIGGER_RESET_MODE, EOT, DCS_CMD_ENABLE in DSI_CTRL on OMAP3), VC init and
VC_VIDEO = VP source + HS, TE_SIZE/long-header computation, stall mode + FIFO handcheck, load
mode, IO pad mode, GPOUT, TFT data lines, CM timings (hsw/hfp/hbp/vsw 1, so `DISPC_TIMING_H/V` = 0
is right), and the enable order (manager not enabled at enable, `dispc_mgr_enable` per update,
no GO bit). Re-applying timings and the VC source per frame (omapfb does) changes no register.

**The difference:** `dispc_ovl_compute_fifo_thresholds()` has a branch for
`FEAT_OMAP3_DSI_FIFO_BUG` (OMAP34xx/36xx) manual updates, but omapdrm only calls it from
`dispc_init_fifos()` with `manual_update = false`. omapfb's `apply.c` passes
`ovl_manual_update()` (= stall mode). The v9 dump has GFX `FIFO_THRESHOLD` = `03ff03c0`
(high 1023, low 960); omapfb would write `03c00380` (high 960, low 896: unit 1 byte, burst
64 bytes, FIFO 1024). **Hypothesis:** this is why DISPC never finishes a frame. Not confirmed
until it runs.

**Patch 0009** (upstream candidate, untested): `dispc_mgr_set_lcd_config()` recomputes every
overlay's thresholds from `config->stallmode` on FIFO-bug SoCs. The DSI encoder calls it before
the manager is enabled, so the first frame (0008) already gets them. Thresholds are in the saved
context; a full DISPC context loss re-runs the initial config (defaults) but also loses stall
mode itself, an existing limitation. For upstream: it sets all overlays, including any routed
to VENC; maybe restrict to overlays on the stall-mode channel.

**Next session (~5 min of screen):** power the phone off first, `scripts/boot.sh
build/zImage-n9-v10-rescue`, then the `display-test.sh` steps (it copies `build/modules`, which
are v10's). First check: `DISPC_OVL_FIFO_THRESHOLD(GFX)` = `03c00380` in the dump, then whether
FRAMEDONE arrives with `n9_cm_preframe` = 0. Don't read omapdss debugfs after blanking. If it
works, fix 0008's early first frame and drop 0011. `/srv/n9-rootfs` still has v9's modules.

Noted, not understood: `DSI_TX_FIFO_VC_EMPTINESS` = `00001f00` (VC0 field 0, VC1 0x1f) while
VC0's `TX_FIFO_NOT_EMPTY` (VC_CTRL bit 20) is 0. Check the TRM meaning if v10 still fails.

#### 2026-12-17: v10 on hardware, FRAMEDONE works, screen black

~15:58, `build/zImage-n9-v10-rescue`, steps run by hand. Logs: `build/hw/display-20261217-154442/`.

- **0009 confirmed:** GFX `FIFO_THRESHOLD` = `03c00380`; `DISPC_CONTROL` = `00018b08` (LCDENABLE
  cleared by hardware), `DSI_VC_TE(0)` = 0, "Framedone received!" for every update, 0 timeouts.
- **Screen black, no glitches (owner).** Two causes in the log:
  1. **0008's first frame broke the panel enable.** 0008 started the deferred first frame in
     `omap_crtc_set_enabled()`, but the bridge chain enables the panel *after* the CRTC. The frame
     (an async work item) was on the link when the panel read its ID: `ACK with ERROR (0x2): SoT
     Sync Error`, `dsi_vc_dcs_read(vc 1, cmd 0xda) failed`, `enable failed (-5)`. The panel
     stayed asleep/display off; later the blank logged "Skipping disable of already disabled
     panel". (In v8/v9 no frame moved, so the ID read worked.) **Fixed in 0008:** the deferred
     flush now runs from `omap_atomic_commit_tail()` after `drm_atomic_helper_commit_modeset_enables()`
     (`omap_crtc_flush_deferred()`).
  2. **DSI backlight at 0.** `panel-dsi-cm` registers its DCS backlight with zeroed `props`, so
     brightness starts at 0 and `backlight_enable()` writes 0 (the Droid 4 uses an external
     backlight, so it never showed). The reference driver starts at 255. **New patch 0010** sets
     `props.brightness = 255`. Setting 255 by hand in v10 changed nothing, as the panel was off.
- **Other issues seen:**
  - Each fbcon damage update waits for a vblank and times out after 1 s with a WARN
    (`drm_crtc_wait_one_vblank` from `drm_client_modeset_wait_for_vblank`): a manually updated
    CRTC has no vblank. Next bug to fix (probably report no vblank for manually updated CRTCs).
  - Unblanking (`fb0/blank` = 0) at 81 s re-enabled DSI, then hung; fb0 still read blank = 1.
    After that the kernel sent frames back to back (~12 ms each). With dynamic debug on (`dsi.c`
    `+p`) the log flood over netconsole stalled SSH (banner timeout); telnet still worked.
    **Don't enable dsi.c dynamic debug next time** (or only briefly).
  - The phone was powered off over telnet with `poweroff -f`.

**Next session:** boot `build/zImage-n9-v11-rescue`, load the modules **without** dynamic debug,
check the panel enable has no error, brightness reads 255, and ask what the screen shows. Then
fix the vblank wait, and blank + poweroff.

- Not done yet: the 10 hidden rows (the reference uses DCS partial mode; check whether rows
  854–863 show), TE, rotation to landscape, backlight/brightness behaviour, and the
  reference's ULPS, L3-hold and low-power-mode handling.

### Next steps

**Phone UI (direction decided by the owner, 2026-12-29).** The long-term goal is Harmattan recompiled for Qt 6 and new Qt Quick, keeping its look and elements, with closed parts reverse-engineered or rewritten. That is a separate, huge task, so no custom UI is built before it. Order:
1. *Done:* a temporary LXQt desktop, below.
2. **Next: a small trial.** Port a Harmattan button, a list and a page transition to Qt 6 and measure them on the phone, to learn how much the port depends on the GPU. No design yet: start with superpowers:brainstorming.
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

**Modem, part 2: call sound (done and merged 2026-12-29).** [Design](superpowers/specs/2026-12-24-n9-call-sound-design.md), [plan](superpowers/plans/2026-12-24-n9-call-sound.md), run inline with superpowers:executing-plans on branch `n9-callsound`. The ledger with every ruling is `.superpowers/sdd/2026-12-24-n9-call-sound/progress.md` (git-ignored, keep it: the final message must list the rulings). Task 6 is open, its base commit is `511bedb`.
- **Calls on 2026-12-29, v49.**
  - Call 2 passed twice (the other side hung up). The microphone is accepted by the owner ("relatively understandable", quality still poor). `n9-callpipe` now sends only the left microphone, the right one is 15-28 dB weaker above 2500 Hz, with +30 dB.
  - **Echo, open:** the other side's voice comes back after 1.3 s (uplink peak -19 dBFS for a downlink peak of -2). Idea: turn the microphone down while only the other side talks. The owner has not said whether it bothers.
  - **Call 3 (headphones) passed** (`build/hw/modem-20261229-114653-call-sound/`, 4 % of the sound lost including both changes; owner: works). Before, the routing was right but the headphones were silent: McBSP2 takes 640 frames ahead and the call's blocks are 512, so the output underran all the time. Fixed with `api.alsa.headroom = 1024` in `81-n9-audio.conf`, no underruns in that call. `call-sound` now fails if more than 10 % of the sound is lost.
  - The accelerometer of this phone is broken: ignore st-accel errors.
- **Resume here.** Start `NOLO_WAIT=14400 build/reference/wait-nolo.sh build/zImage-n9-v50` in the background before any modem test: without it a reset ends in Harmattan.
  1. **Owner's tests on v50, 2026-12-29: passed.** Call (`build/hw/modem-20261229-131900-call-sound/`): the other side hung up, about 1 % of the sound lost, no resets. SMS received (`modem-20261229-132044-sms/`). Both tones clean (`audio-20261229-132134/`). No new kernel errors. `audio-test.sh quick` powers the phone off at its end, so run `modem-test.sh off` before it, not after.

     **After the merge, also passed:** an 8 s tone on the ULT FIELD 3 at 15 % (owner: clean; `bt-20261229-*-v50-tone/`). Unplugged current, rescue, dark, SIM in, modem off: 19.0 / 19.2 mA with CORE retention 97 %, 19.5 / 18.7 without (`power-20261229-134349/`). v47 had 18.5 / 18.8, but with the eMMC unbound; the difference is within the scatter.
  2. Merged into `main` on 2026-12-29 with the owner's OK. Then the owner picks the next feature.
- **Review, 2026-12-29.** Left for later: the speaker's UCM sequence does not switch the earpiece mixer off (matters if PipeWire dies in a call), and `cs_notify()` takes its lock without disabling softirqs (tiny window). Fixed:
  - **Kernel v50** (patch 0095): `ssi_pio_complete()` checks the queue and the interrupt again under the lock. A flush by a modem reset in between could crash the phone as v48 did. From reading, never seen on hardware; `python3 -I scripts/test_ssi_pio.py` covers it. On the phone: link 100/100 four times, once after 30 times open and close with the modem off, 5 of 5 power cycles, `jack-test.sh inject`, `stress` and `rebind`.
  - **Only calls use the earpiece** (`n9-earpiece.lua`, `82-n9-earpiece.conf`): other sound moved there too, at the level of a call. It now waits and returns to the speaker (checked with silence). Streams with the media role Communication are let through.
  - `n9-callaudio` keeps the sound for 2 s if another call waits, tries a failed move again, and survives errors. Taking a waiting call was not tried on the phone.
- **Known limits:** echo for the other side (deferred by the owner), a call with USB unplugged not tested, 16 kHz calls only tested on the PC, music in the headphones is mixed into a call, no reaction if the modem stops sending frames without a reset.
- **Microphone level, 2026-12-24: +24 dB in `n9-callpipe`** (+30 dB and only the left microphone since 2026-12-29). Two calls on v49 without it (`build/hw/modem-20261224-150940-call-sound/`, `-151232-`): steady sound for 60 s, but the owner was "really quiet" on the other phone. Recordings without a call (`build/hw/mic-20261224-152457/`) peak at about -39 dBFS at the ear, in front of the mouth and with the bottom edge free, so it is not the grip; silence averages -79. The first second has a DC offset of -21 dBFS that fades. `micgain.c`: 100 Hz high-pass, +24 dB, limiter at -3 dBFS. `ul_peak_db` is now the level after the gain, not comparable with older logs.
  - **Call with the gain, 15:28** (`build/hw/modem-20261224-152846-call-sound/`): 60 s, 50 frames a second, at most 86 ms waiting, `call-sound: passed`. `ul_peak_db` -3.0 and -3.2 in the first 10 s, at the limiter, then -11 to -21. The cause of the loud start is not known: the owner talking or handling the phone, the caller's voice (-5 dBFS then) coming back from the earpiece, or the offset getting through. If the owner reports a bang or echo at the start, look there.
- **Speaker route after a call.** The second call's test FAILED as PipeWire listed no output route afterwards, with the speaker's profile, sink and mixer switches in place. Setting the same profile or the route again did nothing, another profile and back did. `n9-callaudio` now does that; covered by a host test only, 8 of 8 plain switches on the phone were clean.
- **Not tested:** a call with USB unplugged (Step 5). The root file system is on NFS over USB, so it needs preparation, at most an hour.
- **The v48 crash (2026-12-24 14:50, fixed in v49).** `modem-test.sh call-sound` reset the phone 2 s after oFono started, and Harmattan booted as no waiter was running. Oops in `ssi_pio_complete()`: DATAACCEPT interrupt of channel 1 (speech-control) with an empty queue. A write whose last word is still in the SST buffer is `HSI_STATUS_COMPLETED`, and `ssi_cleanup_queues()` only disarmed `PROCEEDING` ones, so closing `/dev/cmt_speech` with the modem off left the interrupt armed until the modem next came on. The SIGTERM checks after call 1 almost certainly did that. Reproduced on v48 on purpose (`MPU_ENABLE` 0x01000102 after about half of the open/close runs, then the same oops at modem on; `build/hw/v48-reset-20261224-145045/`). v49 (`HSI: omap_ssi_port: Disarm finished messages when a client leaves`): 10 of 10 runs clean, modem on without a crash, link test 100/100 three times, 10 of 10 modem power cycles (`build/hw/v49-fix-20261224-150246/`). **Do not use v48.** Older kernels have the same code, v47 too.
  - Not fixed, only seen in the source: `ssi_pio_thread()` reads the status once per round, so a callback that flushes the port could leave a stale bit for a later channel in the same round.
  - The phone's journal survives a reset (NFS root, UTC): `journalctl -b -1` had the whole oops, although pstore was lost.
- **Call 1** (`build/hw/modem-20261224-120157-call-sound/`): 46 s, 50.0 frames a second each way, 62-90 ms waiting (limit 100), CPU 56 % busy, 8 kHz. The delay seemed small to the owner. The test said FAILED only because `n9-callpipe` was killed by SIGTERM (exit -15) instead of closing the link: a PipeWire thread took the signal. Fixed in `ada8591`, reproduced and checked on the phone without a call (exit 143, now 0), and confirmed by exit code 0 in all three calls on v49.
- **How it works.** `n9-callaudio` (root, starts and stops with `ofono.service`, which is off at boot) watches the calls, selects the earpiece and runs `n9-callpipe` as user `n9`, which moves 20 ms frames between Nokia's libcmtspeechdata (two patches) and PipeWire. Without the earpiece there is no sound, never the loudspeaker. Speaker and earpiece exclude each other in the UCM file, so PipeWire gives each a card **profile** and a sink of its own; switching takes about 2 s, the start of a call is silent. The amplifier's GPIO stayed low during earpiece tones.
- **Earpiece level:** fine 63 (0 dB), `Earpiece Playback Volume` 1; the owner accepted every step up to it with a -12 dBFS tone (`build/hw/audio-20261224-115808/`). Callers peak near 0 dBFS, so calls can be louder than that tone.
- **Speech link:** `scripts/modem-test.sh link` returned 100 of 100 test frames, three times, no SIM needed.
- **Build and install:** `scripts/build-callaudio.sh`, then `scripts/build-rootfs.sh callaudio`. The NFS root has v48's modules and all of this; everything is live on the running phone.
- **Tests on the PC:** `make -C scripts/callaudio-host test`, `test-pipe`, `test-pipe-move`; `python3 -I scripts/test_callaudio.py`; `python3 -I scripts/test_modem_test.py`.
- **Boot v50:** `build/reference/wait-nolo.sh build/zImage-n9-v50` (rescue: `-v50-rescue`); v48's installed modules fit. **Back to v47:** boot `build/zImage-n9-v47` with v47's modules, kept in `build/modules-v47`; `build-rootfs.sh modules` installs from `build/modules`, so copy them there first. All report `7.4.0-n9+`.

**Modem, part 1 (done 2026-12-24, except outgoing calls).** [Design](superpowers/specs/2026-12-23-n9-modem-design.md), approved; [plan](superpowers/plans/2026-12-23-n9-modem.md), approved, run inline. Branch `n9-modem`.
- **Kernel.** The hog patch (old 0045) is gone; `HSI`, `OMAP_SSI`, `SSI_PROTOCOL`, `CMT_SPEECH`, `NOKIA_MODEM` and `PHONET` are built in, so the modem that NOLO leaves on goes off within about 4 s in both images. New: Phonet pipe accept fix (mobile data needs it), spurious SSI error acknowledged, no divisor write to a suspended port.
- **v46a adds the pin fix.** After use, the SSI data and flag lines stay high and feed the unpowered modem: 113-128 mA against 101 (Debian, USB, screen dark, charger in high impedance), proven by disconnecting the pads one at a time. `nokia-modem` now owns `cmt_en` (`/dev/cmt/cmt_en/value`, the path oFono uses) and the port keeps its pins in a DT `sleep` state while it is low. 102 mA before and after three cycles, 101 on v45 with the same method. Raw data `build/hw/v46/leak-*.txt`, `build/hw/v46a/leak-check.txt`.
- **The phone draws less with the modem on, unplugged too** (`build/hw/power-20261223-211111/`, v46a-rescue2, dark, CORE retention 91-96 %, one run of 20 s phases): off 36.0, on 15.8, off 36.7 mA. The step comes within one sample both ways, and the battery voltage is about 8 mV higher with the modem on, so it does not look like a gauge fault. Over USB the difference is the same (81 against 101 mA). v36's 51 mA "on" was the modem as NOLO leaves it, without a link. Likely, not proven: a line still feeds the unpowered modem. The SSI pads and `cmt_rst_rq` are ruled out as the remaining 20 mA (`build/hw/v46/leak-*.txt`). To find it: over USB, modem off, change the other lines shared with the modem one at a time and look for 101 falling to about 81 mA. Stock held at retention draws 8 mA.
  - **2026-12-24, SIM in, over USB** (`build/hw/idle-20261224-103002/`, v46a Debian, dark, charger in high impedance, Wi-Fi down, no oFono, so no radio): off 84, on 81, off 84 mA (`lines-sim-in.txt`, 10 samples a phase). After a fresh boot the same: 85, 81, 85 as the usual sample, with spikes to 200 mA from background work, so the means there are useless (`fresh-boot-sim-in.txt`).
  - With the modem off, no change (84-85) from: `cmt_apeslpx` high, GPIO 34's pad pulled down or up, the cawake pad (GPIO 151) pulled down. `cmt_en` high with `cmt_rst_rq` low draws the same as on (80), and the link comes up, so `cmt_rst_rq` low does not hold the modem in reset. NOLO's `gpio=` list names no further modem line.
  - **Confirmed unplugged, v46a-rescue2, one boot, 20 s phases:** SIM in, off 19.0, on 15.3, off 18.3 mA (`build/hw/power-20261224-104834-sim-in/`); SIM out, off 35.2, on 17.3, off 36.0 mA (`build/hw/power-20261224-105225-sim-out/`). 2026-12-23 without a SIM: 36.0, 15.8, 36.7. So the SIM itself decides it, not what the modem stored.
  - **For measurements: note whether the SIM is in.** The cause inside the phone is unknown (a guess: the SIM's detect line or supply feeds the unpowered modem). Not known either: whether an empty tray differs from no tray.
  - Left against stock held at retention (8 mA): about 11 mA with the SIM in and the modem off. DPLL3 was worth ~4.5 mA when measured without a SIM, the modem being off rather than on about 3-4 mA.
- **User space.** Debian's oFono 2.16 with its `n900` driver works unchanged. It is disabled at boot, as are `dundee` and `ofono-fcc-unlock`. `scripts/modem-test.sh MODE` (modes in its header) starts it and stops it; host tests `python3 -I scripts/test_modem_test.py`.
- **Phone, no SIM, passed:** probe (Nokia, V 92_11w51_3), 10 of 10 power cycles at about 7 s each, three driver unbinds and binds. One `SSI error: 0x01` at the first power-up after a boot, and "Watchdog triggered" about 2 s after each switch-off, are normal.
- **PIN rule changed:** oFono cannot read the attempts left on this modem. The tool asks whether the last PIN entered was correct, tries once, and refuses after a failure until `/var/lib/n9-modem/pin-tried` is removed.
- **SIM tests, 2026-12-24, v46a, T-Mobile PL, SIM without a PIN** (`build/hw/modem-20261224-*`). Passed: registration (6-9 s, EDGE, 65 %), receiving SMS (also after 4 quiet minutes), incoming call answered and held 10 s without sound, data (50 kB at 52 kbit/s over `gprs0`, default route unchanged). Sending SMS: one sent, one arrived, but the tool reported a failure; its fix (state from the D-Bus signal) is tested only on the host. **Not tried:** outgoing calls, PIN entry, the raised SMS timeout with a real message.
  - **Task 5, regressions with the modem registered, passed:** two speaker tones (owner: "heard them both i think"; `audio-20261224-101440`, whose "FAIL: by ear" only means that nobody answered the prompt), Wi-Fi connect in 4 s with 0 of 20 pings lost (`wifi-20261224-101749`; throughput not measured, PC not on the hotspot), and an 8 s tone on the ULT FIELD 3 over A2DP/SBC, fine by ear, with 0 of 16 pings lost meanwhile (`modem-20261224-*-bt`). oFono also lists the speaker as a hands-free modem; A2DP was not disturbed. Idle current while registered not measured.
  - **oFono patches** (`rootfs/ofono-patches/`, on Debian's 2.16-5). `scripts/build-ofono.sh` builds `build/ofono/ofonod`, `scripts/build-rootfs.sh ofono` installs it as `/usr/local/sbin/ofonod` with a drop-in for `ofono.service`; Debian's own file is untouched. After an install, run `systemctl daemon-reload` on a running phone. To go back, remove the drop-in.
    1. **No cell broadcast.** `SMS_GSM_CB_ROUTING_REQ` sent 0.02 to 2 s after the radio comes on resets the modem about 1.5 s later (4 of 4 tries by hand). 19 s after, it only got a "not known" answer. The other set-up messages are harmless. So no public warning messages on this setup.
    2. **Unknown radio mode.** Until 2G had been set once, the modem reported mode 3, which oFono turned into a NULL string, and libdbus aborted it. Reading it is now an error.
    3. **SMS timeout 60 s instead of 5**, as the core sends again (up to 4 tries) when it runs out. A precaution from the source: no duplicate was seen.
  - The modem refuses the 2G setting while the radio is off, so the tool sets it after registering. **The modem kept 2G only over a power cycle**: check the network mode in Harmattan if it stays on 2G.
  - oFono only reports the address of a data connection; the client has to give it to `gprs0` (the tool does).
  - When the modem resets while online, oFono 2.16 can crash with a segmentation fault. Not fixed.
  - `sms` and `call` only receive unless `--outgoing` is given.
  - oFono names `/var/lib/ofono/<IMSI>` after the SIM: do not list that directory in logs.
- **Where it stopped, 2026-12-23 ~21:10 CET (superseded by the SIM tests above).** Updated ~21:30: plan Tasks 1 to 3 are done, Task 4 not started. Phone last known powered off without a SIM and not on USB; not checked again since. No waiter: the one started at 21:11 was stopped, so start a new one with `NOLO_WAIT=3000 build/reference/wait-nolo.sh build/zImage-n9-v46a` before connecting the phone. Everything is committed on `n9-modem`; nothing merged or pushed. The kernel tree is on `n9-v46a`.
- **Next session, in this order:**
  1. *Done:* unplugged current, above.
  2. *Done:* at power-off with the modem on, oFono switched it off (3.9 s to exit, then the usual watchdog message 2 s later; `build/hw/v46a/ofono-shutdown.txt`).
  3. *Done, except outgoing calls: see "SIM tests" above. As planned:* Phone off, the owner inserts the SIM, boot v46a. Needed: PIN, the operator's APN, a second phone, battery at 50 % or more. The last PIN entered for that SIM must have been correct; if unsure, unlock it in another phone first. The owner runs these in their own terminal, as they ask for the PIN and numbers: `scripts/modem-test.sh sim`, then `network`, `sms`, `sms-late`, `data`, `call`. With `--keep` the modem stays on between modes and the PIN is asked only once; finish with `scripts/modem-test.sh off`. `idle-net` measures the draw while registered, but only over USB, so its figure is not reliable.
  4. *Done, see "SIM tests" above. Task 5:* quick audio, Wi-Fi and Bluetooth checks with the modem registered. oFono registers a hands-free profile with BlueZ ("UUID already registered" in its log), so watch the Bluetooth speaker. Then update this file; fast-forward `main` only after the owner's OK.
- **USB failure, once, not explained.** The first boot of `zImage-n9-v46a-rescue` (20:59, from power-off) never appeared on USB; telnetd kept failing with "cannot assign requested address", so `usb0` had no address while the system ran. A replug did not help, volume keys did not wake the screen, and the forced power-off lost the log. Kernel config (apart from the command line), device tree and symbols equal the Debian image's, which then booted fine from power-off. `build/zImage-n9-v46a-rescue2` has the same kernel sources and a new `rcS`: it names the failing step on the screen, lists deferred devices, and retries for 2 minutes; telnetd waits for the address. It booted once, after a warm reboot, with USB working, so the failure and retry paths have not run. The Debian image `v46a` still has the old `rcS`; the next full build picks up the new one.
- Area has 2G, no 3G; the tool sets 2G only.
- **Decisions made along the way:** modem drivers built in instead of modules (a late module would cut a modem that is already booting); the PIN rule above; the modem driver owns `cmt_en`.
- **Back to v45a:** `mv build/modules build/modules-v46-old; cp -a build/modules-v45a build/modules; scripts/build-rootfs.sh modules`, then boot `build/zImage-n9-v45`. oFono can stay installed.

**Headphone plug detection done (2026-12-23).** [Design](superpowers/specs/2026-12-23-n9-headphone-detection-design.md), [plan](superpowers/plans/2026-12-23-n9-headphone-detection.md).
- Patches 0080-0083: `hp-det-gpios` on the headphone card (TWL GPIO 0, high when plugged, 200 ms debounce), ALSA control `Headphone Jack`, and GPIO 40 (TVOUT_EN) held low so that the socket stays in audio mode. LOCAL is now 0084-0085. `CONFIG_SND_JACK_INJECTION_DEBUG` lets scripts simulate a plug.
- UCM `JackControl` makes PipeWire offer "Headphones" only while plugged in. Priorities: speaker 900, headphones 950, Bluetooth 1010.
- **v45a fixes v45.** With devm card registration the GPIO and interrupt were freed twice when the card was unbound, and the fifth unbind and rebind crashed in `gpio_device_find`. 0081 now registers without devm. Module-only change, so the image is still v45. Failing run `build/hw/jack-20261223-185910-rebind/`, crash `build/hw/v45/dmesg-oops.txt`.
- **Phone, passed** with `scripts/jack-test.sh` (modes in its header): real plug and unplug during a tone (at most 2.0 s to the headphones, 0.8 s back, including the time to query PipeWire; the design said about a second, and the owner finds the short break normal; no pop), slow and halfway plugging, headphones in at boot, ULT FIELD 3 keeping the sound and handing it to the headphones, six unbinds and rebinds, `audio-test.sh quick`. The amplifier switches off about 5 s after an unplug. Plug tests ran on v45, the rest on v45a. The first plug run says "by ear: n", which the owner says was a slip. The second has no closing kernel log, as its question was answered after the v45 crash; `build/hw/v45/dmesg-after-plug.txt` covers it.
- Known gaps in the test script: `state` prints but does not judge, a failed `rebind` can leave the card unbound until a reboot, `bt` leaves the speaker at 15 %, a slow owner can outlast the 60 s tone, and a stream that is linked but stalled would pass. Unbinding during playback was not tried. The test tones no longer change the saved volume for music (not yet run on the phone); the 0.5 that they had saved was reset to 1.0.
- **One failure not explained.** In `jack-20261223-194737-inject`, ten simulated changes 50 ms apart ended "in", but PipeWire did not offer the headphones within 3 s. Not known whether it was slow or stuck. As shipped, it did not come back in 12 such bursts, nor in 36 out-and-in changes at 200-600 ms, 18 of them with a busy CPU. That is thin evidence against a rare race. A WirePlumber script that chooses the profile again after every change was also tried (12 bursts and 18 changes, no failure either) and dropped, as nothing showed that it helps. The driver cannot report changes less than 200 ms apart, so the test now uses that. If headphones are ever plugged in but not offered: WirePlumber 0.5.8's `apply-profile.lua` compares with a cached active profile and might skip a change (from the source, not proven); choosing the profile again whenever `Profile` changes would cure that.
- Use `build/reference/wait-nolo.sh IMAGE` to load images: `scripts/boot.sh` gives up if it sees Harmattan in storage mode (0421:0518) first.
- **Possible later, not planned yet: recognise the plug type** as stock does (headphones, headset, video cable, wrong pinout), the base for headset microphones and buttons. Option B in the design. Until then every plug counts as headphones, and a CTIA headset will probably sound thin.
- **Back to v44:** `mv build/modules build/modules-v45a-old; cp -a build/modules-v44 build/modules; scripts/build-rootfs.sh modules`, put the two files in `build/feedback-v45/overlay-v44/` back as `/srv/n9-rootfs/usr/share/alsa/ucm2/conf.d/n9-dac33/HiFi.conf` and `/srv/n9-rootfs/etc/wireplumber/wireplumber.conf.d/81-n9-audio.conf` (root-owned), then boot `build/zImage-n9-v44`. All of v43 to v45 share the release name `7.4.0-n9+`.

**Light and proximity sensor done (2026-12-23).** [Design](superpowers/specs/2026-12-23-n9-light-proximity-design.md), approved; [plan](superpowers/plans/2026-12-23-n9-light-proximity.md), approved, run inline.
- **Task 1 done, v43 on the phone 2026-12-23** (Debian #52, RAM boot, eMMC read-only, 29 of 29 backup files verified). Patch replay matches, no new DT diagnostics, kernel log as on v42a apart from versions and addresses, no failed units. LED, two quiet speaker tones, a 26 ms vibration pulse, Wi-Fi (associated in 3 s, 0 of 20 pings lost) pass; Bluetooth controller powered; `ak8975` probes. Throughput not measured (PC not on the hotspot).
- Touch: three squares within 25 px and both swipes; top left and bottom right logged no taps, only the 2 interrupts of opening the device, as the top left square did on v29 and v40. The driver is unchanged since rc7. The owner uses touch without problems and accepts it: do not chase.
- Sensor ID with `scripts/apds-id.sh`: 0x29, revision 0x01, three equal reads, no ID patch needed. The sensor is on I2C2 = `i2c-1` in Linux. Logs `build/hw/v43/`, `apds-id-20261223-162728/`, `led-20261223-163244/`, `audio-20261223-163516/`, `vibra-20261223-163658-pulse/`, `touch-20261223-163728/`, `wifi-v43/`.
- For regressions use `scripts/audio-test.sh quick` (two tones, about a minute). `speaker` is the 15 minute gain calibration.
- **v44** (kernel `n9-v44`, #53). Patches 0070-0078 extend mainline `tsl2772`, 0079 adds the DT node, LOCAL now 0080-0081. Fixes for every board: read errors are returned, darkness reads 0 lux, 64-bit lux maths (a negative equation used to read as very bright), locking, and reads wait for a valid measurement. New: `amstaos,lux-coefficients` (1 to 5 rows), automatic gain for boards that have it, runtime PM. Replay matches, DT diagnostics as on v43, checkpatch (without sign-off) and W=1 clean.
- Host tests: `python3 -I scripts/test_tsl2772.py` compiles the whole driver against a mock kernel and a simulated chip (`scripts/tsl2772-host/`).
- **Phone, all passed** with `scripts/als-test.sh` (modes in its header). Lux: covered 0, room 212-228, strong lamp at 2 m 807, torch up to 5087. Gain went 8, 120, 16 and back with matching lux. Not checked against a lux meter, and sunlight not tried. Proximity: clear 298-398 (one 678), hand at 10 cm 402-480, 5 cm 629-716, 2 cm and touching 1023 (full scale), torch at 5 cm up to 518, so Nokia's strong light rule was not needed.
- **Thresholds: near above 800, far below 600**, 12 of 12 near and far events. The chip reports values outside a window and repeats while they stay outside, so user space must move the window after each event, as `event()` in `scripts/als_test.py` does.
- Suspends ~2.5 s after the last read, stays on with an event enabled, reloads idle and armed. VAUX1 stays on while the touchscreen is bound. Current saving not measured.
- Next to it: touch still interrupts with the sensor active and suspended, LED brightness writes work. The full `led-test.sh` was not run on v44. A shortened blink check failed at selecting the timer trigger, most likely because `ledtrig-timer` was not loaded (not confirmed). The LED code is the same as on v43.
- `in_intensity0_calibscale` shows the gain of the next measurement, which can differ from that of the raw count just read. Use the lux value.
- Logs `build/hw/v44/`, `build/hw/als-20261223-17*`. The first `bright` run was stopped by the owner with Ctrl-C.
- **Back to v43:** `mv build/modules build/modules-v44-old; cp -a build/modules-v43 build/modules; scripts/build-rootfs.sh modules`, then boot `build/zImage-n9-v43`. v43 and v44 share the release name `7.4.0-n9+`.
- `scripts/upstream-series.sh` still uses v7.4-rc7 for the deferred upstream branches.

**Feedback work done (2026-12-23).** [Research notes](research/2026-12-22-n9-vibra.md), [plan](superpowers/plans/2026-12-22-n9-feedback.md). All tasks are done and `n9-feedback` is merged into `main`. `scripts/vibra-test.sh MODE [--keep]` repeats the vibration tests, modes in its header; everything from `pulse` on drives the motor, so only with the owner holding the phone.

Behaviour to expect: a request during the rest is dropped, not queued. After a cut, refused or failed pulse the effect has to end before the next one counts. **Back to v41e:** `mv build/modules build/modules-v42-old; cp -a build/modules-v41e build/modules; scripts/build-rootfs.sh modules`, then boot `build/zImage-n9-v41e`.

Next feature, not decided: modem, suspend/off mode, upstream submissions (deferred until the whole N9 works).

**History — notification LED and vibration (from 2026-12-22).** [Approved design](superpowers/specs/2026-12-22-n9-feedback-design.md) and [implementation plan](superpowers/plans/2026-12-22-n9-feedback.md). Project branch `n9-feedback`.
- **LED Tasks 1–2.** v41 patch stack 0058–0061 (clock binding, charge-pump off routes R to battery, N9 DT, selected-engine direct-mode fix), LOCAL last. White LED `white:status`, I2C2 (`1-0032` in Linux), GPIO 41, clock 32768 Hz, current and maximum 50 (5 mA). DT and schema checks pass with identical v40/v41 board diagnostics, checkpatch clean except deferred sign-off, full patch replay tree matches. Both images and module set built and installed; backup checks passed. `build/feedback-v41/` has validation logs, hashes and source commit.
- **Hardware v41:** owner confirmed steady full brightness followed by baseline, timer blink and breathing. Register CONFIG 0x64 matches reference; current 0x32, clock self-test OK. Direct PWM 0xff then 0, timer alternates 0x00/0x80, breathing mode 0x2f, mode 0x3f and PWM 0x80 after stop. Finite breathing END sets ENABLE 0xca (R_EXEC hold). Repeated after reload; interrupt left brightness 0, trigger none, engine disabled. Slow blink about every 2 s persists through 25 s with LP5521 module unloaded. The existing GPIO 92 debug heartbeat also produces a visible fast blink; temporarily disabled during observations, restored afterward. The slow baseline blink is independent of LP5521. See reference NOTES.md under “Lights” and the earlier idle investigation. Logs `build/hw/led-20261222-122753/`.
- **Teardown:** v41 logged a final LED brightness write error (-121) on each unload because the chip was disabled before the LED class devres release. Patch 0062 moves disable into a managed cleanup before LED registration (released after LEDs), also covers chip detection failure. LOCAL is 0063. v41a is a module-only change, so the Debian/rescue v41a images are byte-identical to v41 and have matching newly rebuilt modules. `build/feedback-v41a/` logs and hashes; old modules saved as `build/modules-v40` and `build/modules-v41`. Fake-sysfs tests, register mock for both stop paths, ShellCheck all pass. v41a final hardware retest passed: unload during active timer blink, reload, idle unload, reload, both clock self-tests OK, no new LP5521 or I2C errors. Interrupted blink again returned trigger none, mode disabled, brightness and PWM 0, CONFIG 0x64 and OP_MODE 0x3f. Logs `build/hw/led-v41a-20261222-124307/`. Source `e145dd387d0`; final modules in `build/modules`, saved as `build/modules-v41a`, installed in `/srv/n9-rootfs`. Phone powered off, no waiter. Keep v41a for rollback. The v41b review below supersedes the earlier v42 base choice.
- **LED review v41b** (`f3e1069b5af`). Patch 0063 sets current before LED registration, aborts probe on a failed write and updates cached current only on success. Patch 0064 returns engine stop errors through both sysfs interfaces. LOCAL is 0065. The runner now handles SIGPIPE and checks unload, disappearance and reprobe. Run `python3 scripts/test_led_registers.py` against the patched source and `sh scripts/test_led.sh`. Both passed, including the shell cases under Debian armhf dash via QEMU. ShellCheck, checkpatch without sign-off, config check and full patch replay passed. All five affected chip drivers compiled. Only LP5521, LP5523 and LP55xx common modules changed. The NFS module directory matches `build/modules-v41b` and `build/modules`. Both v41b images are copies of v41a. Logs and hashes in `build/feedback-v41b/`.
- **v41b hardware pass, 13:03 CET.** Backup manifest passed. RAM boot, eMMC read-only, both loaded module source versions matched before and after reload. Current register 0x32 (5 mA) both times. Owner confirmed brightness steps, timer, breathing and direct brightness before and after reload. Active and idle unload/reload and interrupted blink passed. Trigger none, engine disabled, CONFIG 0x64, OP_MODE 0x3f, PWM 0. No new LED or I²C errors. Restored debug heartbeat, powered down, confirmed USB disconnect and no waiter. Logs `build/hw/led-20261222-125738/` and `build/hw/led-v41b-20261222-130302/`.
- **Open observation.** The same baseline blink about every two seconds remains visible even during dimming and breathing. It predates the review and persisted with LP5521 unloaded on v41. During the v41b session `debug::sleep` had trigger none and brightness 0, with GPIO 92 reported low in all 16 samples at roughly 250 ms intervals. Sampling cannot exclude brief pulses. The source remains unknown.
- **Blink investigation, host only.** The reference port later resolved the glow described under “Lights”. See `external/rm696_mainline_port/NOTES.md:1932–1936,1956–1957` (cb27c2b). GPIO 92 low extinguished both R&D indicators on their phone. They report blinking with the gate enabled during idle transitions, no confirmed two-second blink with it low. Checked the appended DTBs. Reference a036c7b31 deletes `linux,default-trigger` on `/leds/heartbeat`, v41b inherits `default-on`. Both build in gpio-leds. Our initramfs explicitly requests heartbeat on all LEDs, built in on v41b and modular on the reference build. This accounts for the fast heartbeat. The low samples are in `build/hw/led-20261222-125738/baseline.txt`. Next, watch front and rear together on v41b while tracing GPIO writes and direction changes through heartbeat, low, high, low. Use the heartbeat to identify the trace GPIO number. The trace shows software requests only. A matching rear pulse would help distinguish the R&D path from a front-only source.
- **v41c (d06539e72c4).** Patch 0065 removes the N9 sleep indicator's default trigger. LOCAL is 0066. Removed the initramfs heartbeat loop for Debian and rescue. The heartbeat is still available manually. Backup verification, config, checkpatch without sign-off and full series replay passed. DTB diff only removes the trigger, DT schema diagnostics unchanged apart from line numbers. Both images built, all 819 modules match the live NFS root byte for byte. Debian RAM boot #48, eMMC read-only, both LEDs started at brightness 0 and trigger none. Two isolated ftrace captures (25/8/15 and 15/20/15 seconds low/high/low) show only the requested writes and cleanup on GPIO 604 (GPIO3 offset 28 on this boot), no direction changes. Logs in `build/hw/led-v41c/`, test script and validation in `build/feedback-v41c/`.
- **Visual result.** On v41c Debian the owner saw a brief white front-only flash about every 2 s, including over the steady light while GPIO 92 was high. No matching rear pulse. On v41c rescue the owner reported no blinking around the 25 s USB disconnect/reconnect test. No phase-by-phase observation was recorded. After loading just led-class-multicolor, leds-lp55xx-common and leds-lp5521 in rescue, the light was steady while charging. With both LED class controls at zero, switching `/sys/class/power_supply/bq24153-0/stat_pin_enable` from 1 to 0 and back to 1 gave steady, dark, steady by eye. This identifies the steady charging indication. The first Debian STAT toggle had no visual report. [RM-696 schematic](https://n9.mpw.sh/manuals/Nokia_N9_RM-696_Full_schematics_v1.0.pdf), pp. 3 and 5, shows V1370 shared with CHRG_CTRL line 5 via V4267 and V4261. Do not equate that net directly with N1140 STAT.
- **v41d diagnostic only, reverted.** Same kernel branch, rcS wrote 0 to stat_pin_enable. Debian #49, eMMC read-only, LP5521 self-test OK. Owner still saw the slow flash with both LED controls off and STAT disabled. Charger reported Charging, no fault, STAT 0 throughout 36 samples over ~178 s. Blocking Bluetooth and unloading hci_nokia did not stop the flash. Nor did unloading atmel_mxt_ts (VAUX1 users dropped from 1 to 0). Restored both drivers, both rfkill soft blocks 0, STAT 1, charging, no fault. Owner wants the steady charging light retained. Powered off via systemctl, USB disconnected. Logs `build/hw/led-v41{c,d}/`. Both default images restored from v41c, modules saved in `build/modules-v41c`. The incremental kernel output trees last built the v41d initramfs, so use the versioned images or run the full build script before repackaging. No v41d kernel branch.
- **LED review v41e** (`af88b6bbe4e`). The TI datasheet (SNVS441I, 7.5.2.3) forbids entering load or direct mode straight from RUN, which 0061 did. Stop now goes EXEC hold, disabled, direct, and load mode is entered from disabled. 0064 also returns load mode failures, and stopping with no engine selected succeeds again. Writing `engine1_load` while a pattern runs can still skip hold and disabled, as in the original driver, so write `load` to `engine1_mode` first. `scripts/test_led_registers.py` checks the write order and failed on v41c. Full replay, config check, checkpatch without sign-off and all five LP55xx drivers pass. Only leds-lp5521, leds-lp5523 and leds-lp55xx-common differ from v41c, DTB identical. Logs and hashes in `build/feedback-v41e/`, modules in `build/modules-v41e`.
- **v41e hardware pass, 2026-12-23.** Debian #50, eMMC read-only, both loaded LED module source versions matched the build. An I²C trace of stopping a running pattern shows ENABLE 0xca, OP_MODE 0x0f, then 0x3f, through both `engine1_mode` and `run_engine`. Load while running ends in 0x1f instead. Stop with no engine selected, 20 rapid start/stop cycles, active and idle module reload and interrupted blink passed. CONFIG 0x64, current 0x32, no new LED or I²C errors. The owner watched the full sequence once and thought it looked good. Slow flash still present. Load mode failure is covered by the host test only. `st_accel` failed to probe on this boot with -121 reading WhoAmI, unlike the known 0x3b mismatch, not investigated. Logs `build/hw/led-v41e/`.
- **NOLO transfer failures, 2026-12-23.** Three v41e loads stopped at 0–5 % with "Sending image failed". A Windows VM in VirtualBox had a USB filter for vendor 0421 and captured the phone in every mode, resetting it about 0.4 s after NOLO appeared. VBox.log times match. With the VM off and the filter removed the first try worked. 0xFFFF exits 0 after a failed transfer, so `scripts/boot.sh` still prints "Booted". Check the log for "failed". The VM also held the phone in Harmattan storage mode (0518) several times, no writes known.
- **Slow flash, closed 2026-12-23: accepted by the owner, cause unknown.** On v41e rescue the owner saw it with no modules loaded, and it stayed unchanged through a staged load of Debian's drivers (LP5521, TWL, sensors and touch, audio, mailbox and SSI, cpufreq and crypto, Wi-Fi, Bluetooth) with STAT off, both LED class controls at zero and GPIO 92 low. So neither Debian nor these modules are needed. The earlier "no blinking on rescue" report was misleading, perhaps because the steady charging light hid it. A trace of I²C, GPIO, regulator, clock and cpufreq events shows nothing with a 2 s period, which points to hardware running on its own, not proven. Not tried: unplugging USB in rescue, and comparing with stock. In this run `st_accel` (-121) and `ak8975` (-110) also failed to probe, not investigated. Logs, trace and script in `build/hw/blink-rescue/`.
- **Task 3, first round (2026-12-22).** Nokia's earlier board source, the reference driver and saved pad dumps agree on McSPI2 SIMO and GPIO 182. CLK is the stock FM reset on this revision, and both accelerometer interrupts share the port, so only the data pad may be claimed. On stock (192.168.1.190) spi2.0 and event6 were confirmed, but attaching to immvibed was refused, cause unknown; both event files in `build/hw/vibra-stock/` are empty. Do not retry the attach, it is no longer needed. `scripts/vibra_trace.py` was written for such a capture and is unused.
- **Task 3 done, 2026-12-23.** `scripts/vibra-host/` runs the owner's stock immvibed on the host with a recording shim. 32 fixed 612-byte buffers, one 153.2 Hz sine cycle each, silence 0xaa, little-endian 32-bit words MSB first, sustained full strength 0.764 amplitude. Proposed envelope: generated sine, at most 0.76 amplitude and 1.0 s on, rest at least as long. Table identical in 66 sessions. Setup: `scripts/vibra-host/setup.sh`, then `run.sh`; output in `build/feedback-v42/host-emu*` (Nokia files, never commit). Open: real transfer gaps, SIMO idle level, rated rest time.
- **Task 4 done, 2026-12-23** (kernel `aca69dffc2c`, branch `n9-v42`, started at n9-v41e~1). `drivers/input/misc/nokia-n9-vibra.h` has the waveform and drive limits: 76 %, at most 1 s, rest as long as the drive, one strength for every nonzero request, stop cuts power in atomic context. Run `scripts/dev.sh scripts/kunit-n9.sh` (20 tests, UML), then `scripts/dev.sh scripts/kunit-n9-mutations.sh` (18 broken cores, all must fail). UML in the container needs `TMPDIR=/tmp` (its /dev/shm is noexec; the script sets it). Note that `fixp_sin32_rad()` is only accurate if twopi is a multiple of 360.
- **Task 5 done, v42 built 2026-12-23** (kernel `36f84b70ba1`, branch `n9-v42`). Patches 0066 core and tests, 0067 binding, 0068 driver, 0069 N9 DT, LOCAL now 0070. `nokia-n9-vibra` (module, autoloads) makes the input device "Nokia N9 vibrator" with FF_RUMBLE. Probe keeps GPIO 182 low. Pads 0x21d8 = 0x0008 and 0x21de = 0x000c, as on stock; clock and chip select stay GPIOs. Full replay matches, W=1 clean, the schema rejects a missing GPIO and more than 750 kHz, board diagnostics unchanged, KUnit 20/20 and 18/18 mutations again. The new module is the only module file that differs from v41e. Images `build/zImage-n9-v42` and `-v42-rescue`, modules `build/modules-v42` (= NFS root), logs and hashes `build/feedback-v42/`. The SPI controller driver never reports the rate it used, so probe only insists on 750 kHz being requested.
- **Task 6, host part, 2026-12-23** (v42a, kernel `fb9bb464777`, branch `n9-v42`). LOCAL patch 0071 adds the module parameter `amp_off` (load time only, default off). It is separate so that the driver patch stays upstreamable. Only `nokia-n9-vibra.ko` differs from v42, the image is the same file. Modules `build/modules-v42a` (= NFS root), hashes and commit in `build/feedback-v42a/`. `python3-evdev` 1.9.1 and Python 3.13 are now in the NFS root and import under armhf emulation. `python3 -I scripts/test_vibra_test.py` (26 tests, fake evdev and synthetic traces), KUnit 20/20 and ShellCheck pass, full patch replay matches. The wrapper was also run against a fake phone: all modes, and refusals for a high GPIO, a wrong pad, a writable eMMC, a failed client and a powered amplifier in `timing`. Nothing of this has run on the phone.
- **Task 6 on the phone, 2026-12-23: vibration works** (v42 image, v42a modules, Debian #51, eMMC read-only, backups verified). Amplifier off, 45 transfers: 612 bytes in 6.68 ms (6.65 to 6.68), gaps 61 µs median and 91 µs at most, GPIO 182 never high. So a cycle takes about 6.74 ms and the carrier is near 148 Hz, not 153. Live: one 20 ms pulse was on for 22.3 ms, the owner felt it ("buzz i think"). `stop` 200.6 ms, `close` 201.1 ms, `interrupt` (client killed) 213.0 ms, `repeat` 203.1 and 199.9 ms with the request during the rest dropped. The owner confirmed that all of them felt normal and that `repeat` gave two separate buzzes. GPIO low after each, no new kernel complaints. Two gaps of 1.9 ms were seen in `stop` and `interrupt`. The accelerometer pads read 0x0104, which is what our DT sets; 0x0114 is the stock value and differs only in the pull direction with the pull off. `st_accel` failed again with -121, as on v41e. Logs `build/hw/vibra-20261223-*`. **Regression passed:** `led-test.sh` before and after a driver reload (owner: as expected, slow flash as always) and `audio-test.sh speaker` up to full scale at fine 63 (every tone clean, no new audio or DMA warnings, amplifier low after each). Right after that script restarts PipeWire the speaker amplifier goes high for a few seconds, then low by itself. Logs `build/hw/led-20261223-155523/`, `build/hw/audio-20261223-155736/`, `build/hw/vibra-v42a/`.
- Audio is complete. Idle investigation and upstream submissions remain deferred.


00. **Audio (phase 3): done on v40 (2026-12-21), all seven tasks.** Design
   `docs/superpowers/specs/2026-12-20-n9-audio-design.md`, plan
   `docs/superpowers/plans/2026-12-20-n9-audio.md`, branch `n9-audio`, merged into `main`.
   Plug detection: done on v45a, see above.
   **Back to v38 if v40 misbehaves:** `mv build/modules build/modules-v40; cp -a build/modules-v38 build/modules; scripts/build-rootfs.sh modules`, then boot `build/zImage-n9-v38` (kernel branch `n9-v38`).
   **Open, not measured: the speaker amplifier after a crash.** The TWL keeps its GPIOs over a warm reset, and the rescue image loads no audio drivers, so after a crash during speaker playback the amplifier may stay on there until `audio-rescue-load.sh` runs. On Debian (v37a, reboot during playback) the pin read high at 64 s of uptime and low at 71 s; earlier in that boot it was not read.
   **WirePlumber note:** `wpctl set-default` is broken on armhf in Debian trixie's WirePlumber 0.5.8 (`Node '<id>' not found`; upstream #773, fixed in 0.5.9). Switch the default sink with `pw-metadata -n default 0 default.configured.audio.sink '{"name":"<node.name>"}'`. **This choice is saved and beats the priorities** (+30000), so a Bluetooth speaker no longer takes over, also after a reboot; the one saved in Task 6 was cleared on 2026-12-21. Back to automatic, as user `n9`: `pw-metadata -n default -d 0 default.configured.audio.sink`.
0. **Idle power: 19 mA dark with a SIM in and the modem off (v46a, 2026-12-24); the 35-36 mA below were without a SIM.** **35-36 mA dark on v36 (2026-12-20). Chips and unused domains ruled out since.
   Stock idles at 3 mA, 8 mA when held at retention. Parked; see "Parked" below.** Use `scripts/power-log.sh` (modes `panel`, `ret`, `modem`, `chips`, `rest`, `dpll`; each 1.5-3 min unplugged).
   **cpufreq/cpuidle: CORE and PER retention done on v35 (2026-12-20, branch `n9-core-retention`, merged into `main`).**
   Modules identical to v34's. Results:
   - **v35-rescue, cable out** (`build/hw/coreret-20261220-103623/`): idle phase of 29 s: CORE in retention 87 % of the time
     (281 times), PER 90 %. With a checksum of 4 MB in RAM every 2 s: CORE 78 % (283 times), 13 checksums, 0 wrong.
     **So CORE does retain with DPLL3 locked; workaround 2 is not needed.** Only 13 checksums: a longer run would say more.
   - PER retains with the cable in, too; CORE stays ON then (musb). Both watchdogs fed, up > 3 min, no kernel errors.
   - **v35 Debian, cable in** (`build/hw/pmstress-20261220-104043/`): voltages match at 300/600/800 MHz, 670 checksums, 0 wrong.
     The udev rule `72-n9-runtime-pm.rules` is in `/srv/n9-rootfs`; UART3 suspends with it. CORE retention in Debian is
     not tested (the NFS root needs the cable).
   - **Power measured** (`scripts/power-log.sh`, `build/hw/power-20261220-110610/`, v35-rescue, cable out, fb0 blank = 1
     (**but the owner saw the display on during the run**, so the figures include the panel),
     LEDs off, one boot, alternating phases of 2 min, gauge read every 2 s):
     all states allowed 82.7 / 82.3 / 82.8 mA (CORE in retention 90 %), C4 and deeper disabled 82.6 / 82.6 / 82.6 mA
     (CORE 0 %); C1 only 153 mA. ~346 mW at 4.19 V. **So C3 saves ~70 mA and CORE retention nothing measurable (< 1 mA).**
     Gauge not checked against a meter; an offset would shift all phases alike, not the differences.
   - Checksums with CORE retention at 79 %: 105, 0 wrong (with the earlier 13: 118).
   - `wait-nolo.sh` now takes any USB port. It only watched 8-4; the cable went back into 8-5 and the phone booted Harmattan.
   - **Update 2026-12-20 ~11:20 CET: the panel was lit in the run above; with it dark, idle is ~51 mA (~212 mW).**
     `scripts/power-log.sh panel` (`build/hw/power-20261220-111814/`, v35-rescue, cable out, 25 s phases): dark 59.9 (one
     4 s bump to 95 mA, cause unknown; otherwise 51), lit 100.0, dark again 50.9 mA. Panel and display path ~49 mA with console text.
     - Cause (`scripts/panel-check.sh`, `build/hw/panel-*/`): DRM's first connector poll, 10 s after omapdrm binds
       (~14.5 s after boot), sends one hotplug event; fbdev then commits the mode again and lights the panel, and
       fb0/blank still reads 1. The scripts blanked before that. Writing 1 works (vmmc2 to 0 users at once) and, after the
       poll, holds (watched 32 s). `power-log.sh` and `core-ret.sh` now wait for 20 s uptime; check vmmc2's users, not fb0/blank.
     - A normal boot is not affected for long: consoleblank=60 blanks after the poll.
     - Retention voltage is set up: PRM_VOLTCTRL 0xA (AUTO_RET), VC command 0x30201E00 (on 1.2 V, retention 0.975 V).
       Registers only, the rails were not measured.
     - Repeated dark (`power-log.sh ret`, `build/hw/power-20261220-112055/`): 51.0 / 50.8 mA with CORE retention, 51.7 / 51.5
       without (6 samples each, sd up to 1.1). So retention saves about 1 mA at most; the conclusion stands.
   - **The modem was on, ~15 mA** (`power-log.sh modem`, `build/hw/power-20261220-112352/`): 51.0 mA as booted, 36.7 / 35.7 mA
     (~150 mW) with cmt_en (GPIO 23) held low; the step comes within one sample. Not driven by our kernel, the line read high.
     Patch 0045 holds it low with a GPIO hog (LOCAL now 0046); kernel v36 = v35 + 0045, DT only. **A modem driver must remove the hog.**
     **Confirmed on v36-rescue** (`build/hw/power-20261220-112940/`): dark 36.1 / 35.1 mA, lit 83.8, CORE retention 93 %, no errors.
     Supplies in use with the cable out and the panel dark: only VEMMC, vio, VDD1/ABB and the TWL's own (vintana1/2, vintdig,
     vpll1). The USB, Wi-Fi, panel and VAUX supplies are off.
     - Do not use the trace option "stacktrace" with return probes: the ARM unwinder oopsed and the console hung.
   - **Chips ruled out, DPLL3 is the lead (2026-12-20 ~11:55 CET, v36-rescue, cable out, 20 s phases, branch `n9-idle-chips`).**
     - `power-log.sh chips` (`build/hw/power-20261220-114423/`): 35.3-36.2 mA in every phase, with the lines of Bluetooth (wake
       only; reset, GPIO 26, is in mode 7 with a pull-down, so not driven), GPS, NFC, DAC33, and FM/LED/vibra/TV-out held low one
       after another. No change needed for them. NOLO leaves most of these lines undriven with the input buffer off, so "in 0" says nothing.
     - `power-log.sh rest` (`build/hw/power-20261220-115103/`): SGX off and CAM in retention 35.0 / 35.3 mA, both on but idle 36.0,
       eMMC unbound too 34.7. At most ~1 mA each, within the noise. SGX and CAM never leave "on, inactive" by themselves
       after boot; a software wake and sleep of their clock domains (CM_CLKSTCTRL 2, 1, 3) makes them go.
     - VAUX1 and VMMC1 are on until the regulator cleanup ~34 s after boot, then off in the TWL's registers too.
     - **The oscillator never stops:** with GPIO 92 high the front (white) and back (red) lights show sys_clkreq; they were steady (owner)
       while CORE was in retention 96 % of the time (45.5 mA with them lit). CM_AUTOIDLE_PLL reads 0x8: DPLL3 is always
       locked, by our patch 0043 (advisory 1.85, workaround 1). That keeps the oscillator on;
       the current with DPLL3 stopping is below.
     - **DPLL3 measured (owner's OK, one-off, `power-log.sh dpll`, `build/hw/power-20261220-115419/`):** locked 34.7 / 35.0 mA,
       automatic **30.5 mA** (6 samples each), so stopping it saves ~4.5 mA (13 %). 11 checksums, 0 wrong, no crash, over ~40 s:
       too short to call it safe. The lights were on for the second half but nobody watched them; that phase's mostly 35-36 mA, checksums
       included, against 45.5 with them steadily lit suggests they were mostly dark, so the oscillator did stop. Not confirmed by eye. Back to locked afterwards. **~30 mA remain unexplained, so DPLL3 is a part, not the main cause.**
     - A proper fix is workaround 2, as Nokia: DPLL3 automatic only around CORE idle, with L3 at OPP50 and VDD2 at OPP100's voltage
       (reference: `clkt34xx_dpll3m2.c`, `omap3_l3_idle_enter()`). Never ship automatic mode without it. The `dpll` mode needs the owner's OK each time.
   - **Stock Harmattan: 3 mA (2026-12-20 ~12:08-12:18 CET, `scripts/stock-power.sh`, `build/hw/stock-power-20261220-121803/`).** Cable out, 10 min:
     - BATTERY_CURRENT (positive = discharging) settled in ~2 min, then 3.5 mA mean with a sample every 2 s (n 106) and 3.0 mA every 10 s
       (n 31, min 3, max 4), ~4.20 V, ~13 mW. So the sampling costs little, and **~32 mA of our 35-36 mA is real, not a gauge offset**.
     - Idle states over the last 150 s: C7 98 % of the time, CORE OFF for as long; PER OFF most of the whole uptime; SGX, CAM, DSS and
       USB host OFF. **Stock's 3 mA is with OFF mode, so this run cannot say how much is OFF itself and how much the TWL's sleep
       scripts, which OFF triggers.** Answered by the retention run below: OFF is ~5 mA.
     - Stock's regulators at that moment (kernel state, not the TWL's registers): vmmc1, vmmc2, vaux1, vpll2, vintana1/2, vintdig, vpll1, vio
       "enabled"; vemmc, vsim, vaux2/3/4, vdac, VUSB* and vsdio off. 3 mA in spite of that, so some may be in a TWL sleep
       mode (not checked).
     - Limits: the value is BME's, in whole mA; its gauge plugin has a `_current_gain`, not checked. The coulomb counter did not move (its
       unit looks like mAh, too coarse). Display files read "enabled" throughout, so they do not prove the panel dark; 3 mA does.
       Flight mode, Wi-Fi, Bluetooth and the standby screen were as asked, not confirmed in the log. The phone clock was wrong (2011).
     - Aegis refuses I2C to everyone but BME (EPERM on I2C_RDWR and I2C_SMBUS, also as devel-su root), hence Nokia's `bmedatalogger`.
       So the TWL's registers cannot be read on stock that way either.
     - The log also has cpuidle, pm_debug, interrupt and regulator snapshots (start, middle of each phase, end) for comparison.
     - By the way: BME says the battery is LI4V35, 4350 mV maximum; our kernel charges to 4.20 V.
   - **Stock held at retention: 8.0 mA (2026-12-20 16:25-16:31 CET, `scripts/stock-power.sh ret`, `build/hw/stock-power-20261220-163052/`).**
     `pm_debug/enable_off_mode` 1 -> 0 -> 1 as root (it reads back, so Aegis allows it), cable out, a sample every 10 s:
     - OFF 3.2 mA (n 5), retention **8.0 mA** (n 10, every sample 8), OFF again 3.3 mA (n 7). CORE OFF 97-98 % of the time in the OFF phases,
       CORE in retention 97-98 % in the other. So OFF saves ~5 mA, and stock in the state we reach draws ~27 mA less than we do.
     - DSS, CAM and USBHOST were in RET then, SGX and IVA2 OFF.
   - **The TWL's sleep settings are not the cause (desk work):** its sleep script and remaps act when the SoC drops nSLEEP1 (sys_off_mode),
     which needs OFF; sys_clkreq (its third input) never drops while DPLL3 is locked. Our registers (decoded from the `chips` run) differ from
     Nokia's in VDD1 (sleep: SLEEP, Nokia's OFF) and the LDOs (SLEEP, Nokia's ACTIVE). Nokia's whole table and scripts are in the reference's `twl4030-power.c`
     (`n9_rconfig`, `n9_scripts`), needed for OFF mode only. With them the N9 must reboot by the global software reset:
     the reference's phone stayed dead until a battery pull otherwise (its NOTES.md, "CORE OFF").
   - Our registers at idle look clean (`build/hw/coreret-20261220-103623/`): CORE and PER functional clocks 0, IVA2 RET, EMU off.
   - **Half-powered chips, speaker amp, panel reset: ruled out (2026-12-20 ~16:35-16:45 CET, v36-rescue, 20 s phases).**
     - `power-log.sh supply` (`build/hw/power-20261220-163830/`): as booted 35.8 / 36.3 mA; VAUX1 on 44.0 (the touch chip runs); VMMC2 on too 44.5;
       both on with touch (GPIO 81) and camera (97) in reset 34.7; both off, resets held 34.2. Group registers read back 0x2e / 0x00, so the writes took
       (the state and voltage reads in the log are empty, a script flaw). So the supplies cost nothing by themselves and leaving them off is fine.
     - `power-log.sh amp` (`build/hw/power-20261220-164150/`): TWL GPIO 7 (speaker amp enable) floats on our kernel, an input without a pull. Driven low 36.5,
       panel reset (GPIO 87) low too 35.0, as booted 36.0 / 35.5 mA. No saving, but the pin should still be driven low once there is an audio driver.
     - The flash chip (AS3645A) holds its reset values, output off (read over I2C). Full dump with the cable out in the `supply` log: TWL, pads, GPIO, clocks.
       All DPLLs but DPLL3 (and the MPU's, awake) stopped, no functional clocks, TWL codec and USB PHY off.
   - **6.18 reference, rescue shell, OFF mode off** (`scripts/idle-compare.sh`, `build/hw/idle-6.18.55-n9-reference-ga036c7b31b72-20261220-164746/`): 59-64 mA, CORE and PER
     never in retention (UART3's clock on, VAUX1 on), so not comparable as it is. Its retention command voltage is the same as ours (0x1E).
     `idle-compare.sh diff DIR1 DIR2` lists the registers that differ. **End a reference session with `poweroff`, never a reboot into our kernel** (TWL scripts, above).
   - **Retention voltage (`power-log.sh volt`, `build/hw/power-20261220-165406/`, 20 s phases):** RET command 0.975 V 36.0 / 36.0 mA, 1.2 V 38.5,
     stock's 0.8375 V 35.0 (VOLTSETUP1 raised to 0x110 for it), 3 checksums, 0 wrong. So the drop does happen, and stock's value would save ~1 mA.
   - **SDRAM CKE pads (`power-log.sh cke`, `build/hw/power-20261220-165627/`):** 0x0118 (pull-up) 35.7 / 36.5 mA, 0x0100 (as the reference, after Nokia and
     SPRZ319F 1.40) 35.8. No saving, 0 of 3 checksums wrong. Worth taking over with OFF mode.
   **Parked (2026-12-20).** Ideas not tried, in the order I would take them:
     - a known-good to compare with: the 6.18 reference made to retain in the rescue shell (UART3's clock and its CORE blocker), at the same gauge;
     - our drivers loaded in the rescue image (or v36 Debian with its root off NFS): Harmattan's drivers may put a chip to sleep that nobody does here;
     - whether the SDRAM really enters self-refresh in retention (omap3_do_wfi asks for it; not verified).
     Also boot v36 Debian once (DT change only, modules as v35's).
   (b) OFF mode as its own design; worth ~5 mA (measured on stock), so after the retention waste. All warnings below still hold (secure RAM, advisories 1.84/1.85,
     SDRC, GPIO pads): do not just enable it.
   (c) DPLL3 workaround 2, ~4.5 mA (above).
     **Done on v47 (2026-12-24), off by default** (`echo 1 >/sys/module/dpll3_idle/parameters/enable`, or `dpll3_idle.enable=1`). [Design](superpowers/specs/2026-12-24-n9-dpll3-idle-design.md).
     - `power-log.sh dpll3` (`build/hw/power-20261224-110541-v47-dpll3/`): locked 18.5, stopping 16.0, locked 18.8, stopping 16.2 mA, CORE retention 96-97 %. So 2.5 mA, not the 4.5 of 2026-12-20 (then without a SIM and without the rate change).
     - `power-log.sh soak` (`build/hw/power-20261224-111352-v47-soak/`): 5 min, 1,989 stops, 133 checksums of 4 MB, 0 wrong.
     - About 30 % of the retention entries were refused, because a clock was still on; which one is not known (a guess: I2C, from reading the gauge every 2 s).
     - Both SDRC chip selects are in use (refresh 0x5b701 each). The reference port's switch only programs the first.
     - With USB plugged in CORE does not retain, so on Debian over NFS `stops` stays 0: there the test only shows that nothing else broke (`build/hw/v47/debian.txt`).
   Background on the patches:
   - **0041, the running OMAP watchdog.** hwmod kept it in no-idle, and then CORE never idles although
     every status bit looks idle (found by the reference, NOTES.md "CORE retention found: the watchdog"). 0041: ti-sysc,
     force idle only.
   - v34's clocks decoded: CORE_FCLKEN1 0x16000 = UART1, UART2, I2C2; FCLKEN3 0x6 = temperature sensor (0042) and USB TLL;
     PER 0x40800 = UART3, UART4. 0044 turns UART1/4 and the USB host off; UART3 gets a 3 s autosuspend (rcS, and udev
     `72-n9-runtime-pm.rules`, in the live `/srv/n9-rootfs` since 2026-12-20). UART2 stays on while Bluetooth is up.
   - **Memory safety, 0043:** TI's SPRZ319 advisory 1.85 (read in TI's PDF): DPLL3 in automatic mode, as mainline sets
     it, can release the SDRAM controller before DPLL3 locks on a wake from CORE retention. Harmless only while CORE never
     idles. **Never boot a kernel with 0041 but without 0043.** Workaround 1 (DPLL3 always locked) is in. CORE
     retains with it (above). Advisory 1.84 rules it out for OFF and open switch retention, so OFF mode has to solve this again.
   - Later: I2C's 1 s autosuspend (the script sets 0 at run time), PRM_CLKSETUP 10 ms -> 3.45 ms as stock.
   - Kernel tree: `external/linux` is on branch `n9-v36` (= the exported patches); before it `n9-v35c` (= the exported patches; same code as the booted `n9-v35b`,
     only the messages differ); `n9` is still v34, `n9-v35` a superseded draft.
   First half, for reference:
   First half done on v34 (2026-12-19; v33 before it: `build/hw/pm-20261219-231544/`). Phone off.
   - **v34 needs its own modules** (now in `/srv/n9-rootfs`; same release string). To boot v33 or older, first
     put its modules back: `build/modules-v33` has v33's, the module step is `scripts/build-rootfs.sh modules`.
   - **VDD1 fixed (patch 0040).** Before it, cpufreq wrote the TWL's VDD1_VSEL over I2C1, while `twl-core`'s
     SMARTREFLEX_ENABLE gives VDD1 to the SoC's voltage controller, whose "on" level stayed 1.2 V. By the
     reference's account the TWL then ignores VDD1_VSEL, so **every kernel before v34 may have run 800 MHz at
     1.2 V instead of 1.325 V all the time** (since cpufreq_dt loaded, v20 or earlier). Not proven: the rail was
     never measured. Keep it in mind for unexplained crashes on older kernels (the OBEX-push one); no link shown.
     `scripts/pm-stress.sh` on v34: controller and processor match the OPP at 300/600/800 MHz, 678 checksums
     with 0 wrong, 446 clock changes. `systemctl reboot` works (NOLO within 9 s, v34 again), although
     cpufreq goes to its suspend OPP (300 MHz, 1.0125 V) on the way down.
   - **C3 works:** 94 % of 20 s idle in C3, clock mostly 300 MHz. v33 was ~100 % C1 because `omap3_isp` keeps
     its IOMMU, and so `cam_pwrdm`, on from probe. `CONFIG_VIDEO_OMAP3` is therefore off; **the camera phase
     must turn it on again and fix that** (the IOMMU attached only while streaming, or runtime PM for the ISP).
   - C4 is never chosen. C5 (CORE retention asked for) 84 times early in boot, but CORE and PER never left ON.
     Functional clocks still on: UART1-4 (no autosuspend on the ports without a device), I2C2, and the USB
     host (`usbhshost` + EHCI/OHCI active, nothing attached); musb too, being the link. First candidates:
     disable the unused UARTs and the USB host in DT. CORE will probably need USB unplugged to show it.
   - CPU sensor 60 degC, as on v33 (62); mainline calls this bandgap unreliable. Power not measured.
   - **OFF mode is off**, because our `twl_power` is plain `ti,twl4030-power`: `enable_off_mode` = 0, so
     retention is the deepest state. The chip is ES1.2, so erratum i583 does not block CORE OFF in the code.
     **Do not write 1 to `pm_debug/enable_off_mode`**, nor use a `ti,twl4030-power-idle*` compatible, yet:
     the reference needed many fixes first, among them the HS secure RAM saved before every CORE OFF
     into memory below 0x90000000 (mainline: once at boot, kmalloc), SDRC_POWER restored on 3630 too, GPIO
     pads held over PER OFF (erratum 1.45), L2 AUX restored through the PPA, wake-enabled pads, Nokia's TWL
     sleep scripts.
   - SmartReflex class 3 is built in, autocomp off by default; leave it off. The reference had to stop
     it around every voltage change.
   - 1 GHz: mainline allows it only on speed-binned chips, as turbo. Nokia ran every N9 at 1 GHz. Owner's
     choice, later.
   - Other candidates from the reference, only if measurements ask for them: Nokia's measured C-state
     latencies (mainline's generic table differs a lot), erratum 1.107 at boot, `&sham` disabled (it kept
     its interface clock on), the idle fallback `omap3_pm_idle` calling `omap3_do_wfi` from C (crashed the
     reference on a governor change: **do not change the cpuidle governor at run time**).
   Order: (1) CORE and PER retention (done, v35); (2) OFF mode last, as its own design. Real power figures need USB unplugged (the
   gauge logs to RAM, or over Wi-Fi), since musb holds CORE on while connected.
   Still open from before, when the hotspot or the speaker is out anyway: Wi-Fi during A2DP, idle current at
   20 dBm (1a, "Not measured").
0b. **Magnetometer: done (2026-12-19, v33, branch `n9-magnetometer`, merged into `main`).** AK8975, i2c3 0x0f = `2-000f`, IIO device
   named `2-000f`. Patch 0039 adds `vdd-supply` = `vaux1`, `vid-supply` = `vio` and Nokia's mount matrix;
   `CONFIG_AK8975=m` pinned. Modules are unchanged from v32. The ak8975 schema check is clean for the node.
   `scripts/mag-test.sh start` / `stop DIR` (`build/hw/mag-20261219-230733/`):
   - 25 samples/s over sysfs, 0 bad of 3805, noise ~1 uT per axis, ~0.35 uT per count; polled (no DRDY GPIO);
   - signs: +z, -z, +y, -y and right edge up (+x) all read as the IIO convention wants, so the matrix is right
     as it is. Left edge up was only held tilted (x +35 but y +40 uT), so it did not count by itself; x is
     also fixed by y and z, the matrix being a proper rotation;
   - field 53 uT by sphere fit (~50 expected), but the fit is rough: residual 10 uT, and screen down read
     76 uT. Probably something magnetic nearby; not checked;
   - **hard-iron offset ~150 uT** (x 118, y 6, z 90 in the phone's frame), about three times the Earth's field:
     a compass needs calibration in userspace. Whether Harmattan saw the same offset was not checked;
   - power: the chip suspends between reads. With the touchscreen unbound, VAUX1 really turns off and 50/50
     reads from cold match the powered ones, so the driver's 500 us wait is enough (Nokia's waited 50 ms).
0a. **Keys: done (2026-12-19, v32, branch `n9-keys`).** Mainline's DT and drivers work as they are; both
   options are now pinned in `kernel/n9.config` (no rebuild: the config already had them).
   `scripts/keys-test.sh start` / `stop DIR` logs both devices with the power key inhibited. Results:
   - volume: 3/3 short presses each, up/down not swapped (upright portrait), holds autorepeat, both keys
     together are seen and released; 0 key IRQs in 10 s idle;
   - power: 2 of 3 short presses seen, one 1.85 s hold seen; 6 IRQs for 6 edges, so the missed click never
     reached the chip. The owner says this unit's power button is worn: do not chase missed presses;
   - one press without the inhibitor: the phone turned off (owner) and left USB and the network.
     Orderly shutdown seen by the owner on the panel (systemd stopping its services). The journal was not
     read: `journalctl -D` on the host skipped the live `system.journal` (EAGAIN; needs sudo, and most
     likely a copy, if a later session wants it).
   - For the owner later: what a short power press should do once there is a UI (blank the display rather
     than power off).
1. **Touchscreen: done on factory settings (2026-12-19, kernel v29, branch `n9-touchscreen`,
   merged into `main`).** Design `docs/superpowers/specs/2026-12-19-n9-touchscreen-design.md`, plan
   `docs/superpowers/plans/2026-12-19-n9-touchscreen.md`, executed inline. Patch 0034 (LOCAL -> 0035);
   `CONFIG_TOUCHSCREEN_ATMEL_MXT=m` pinned in `n9.config`; session script `scripts/touch-test.sh`
   (installs `build/modules` over SSH, dumps the chip's objects read-only via the driver's `object`
   attribute, markers on fb0, IRQ count per tap; `--summary DIR` redoes the summary). Findings:
   - the factory T9 orientation reports X along the panel's long side, Y against the panel's X:
     fixed in DT (`touchscreen-swapped-x-y`, `touchscreen-inverted-y`; the core inverts before swapping);
   - the GPIO 61 pad is already mode 4 input pull-up (0x011c) from NOLO: no pinctrl; edge-falling IRQ
     fine (idle growth 0);
   - mainline's driver writes T7 (run/deep sleep) and a T6 CALIBRATE on every input open/close: RAM
     only, never BACKUPNV, so the "nothing to NVM" rule holds;
   - open, not proven: the first square of each session got no touch-down (v29: 2 IRQs, 0 events).
     Likely a finger during the open-time calibration (factory T8 anti-touch recal is off, T8[4..7] = 0);
     check again once a UI keeps the device open.
   Hard rule stays: **no `maxtouch.cfg` in the rootfs**, never `update_fw`/`update_cfg`. Later (design
   Approach 2): Nokia's `RM-696_Pyrenees_SMD_ES40_V1_6.bin` into the chip's RAM only, at probe and
   reset, when a UI needs edge swipes; it may change T9 ORIENT, so recheck the DT axis properties then.
1a. **Wi-Fi: done on v32 (2026-12-19, five sessions, branch `n9-wifi`, merged into `main`): 20 Mbit/s up, 22 down,
   0 % ping loss, the first auth after a firmware boot is acked.**
   **Start here:** Wi-Fi is finished; everything below is history. Next is item 0.
   - Closed: first-auth no-ack (0038, 4a item 3); TX power reset to 0 dBm on idle changes (0036); runtime
     PM reference leak with an unset TX power (0037); slow download (BlueZ LE background scan, 4a item 2).
   - Not measured: Wi-Fi during A2DP; 5 GHz connect; idle current at 20 dBm (the 161 mA was at 0 dBm).
   - v32 was tested as modules on the running v31 image (the fix is modules only); `zImage-n9-v32` itself
     first booted in the keys session (0a), Wi-Fi not exercised there.
   **History, in order:**
   1. **Done (off the phone, 2026-12-19 ~14:30): findings and ranked hypotheses below.**
   2. **Done (off the phone): the first-auth no-ack, hypothesis A below.**
   3. **Done: no kernel build needed for the next session.** Every test below runs on v30 as it is:
      `scripts/wifi-test.sh` has two new single stages (not part of `all`), `rxdiag` and `authdbg`.
      `sh -n` passes and the helpers were tested offline (shellcheck is not installed). Not yet run on
      the phone.
   4. **Done: diagnostic session 3 (2026-12-19 ~13:42-14:08 host time, v30,
      `build/hw/wifi-20261219-134323/`, hotspot on 2.4 GHz ch 1 this time, was ch 6).** Ran probe (pass),
      connect, authdbg, three hand-run auth tests, a TX power sweep, rxdiag. Results:
      - **Download not slow this time:** connect 8.02 Mbit/s down (5 retransmits in 20 s; session 2 had
        9-24/s), 5.33 up, 0/20 ping loss. rxdiag base 9.54, base2 10.2. **But the loss comes in bursts:**
        for a few minutes mid-session the phone lost 30-65 % of pings to the hotspot at every TX power,
        then 0/20 side by side with the PC (PC 0/20 throughout). Session 2's slow download was probably
        one of those stretches (channel 6, or whatever causes the bursts); not reproduced on demand.
      - **rxdiag (10 s iperf3 -R each):** base 9.54 / **coexoff 17.6** / **btblock 13.8** / nostbc 7.97 /
        noampdu 8.81 / noht 7.34 / base2 10.2 Mbit/s; 0 % ping loss in all. **Hypotheses 1 and 3 (RX
        aggregation, STBC): not supported.** Bluetooth coexistence (hypothesis 4) costs ~half the
        download even with no BT traffic (BlueZ only page-scanning). fw_stats: `rx_out_of_mem` ==
        `rx_dropped` grows 2000-5800 per run, roughly with throughput, `rx_fcs_err` 6500-16000,
        `isr_rx_mem_overflow`/`rx_hdr_overflow`/`aes_decrypt_fail` 0. With 0-17 TCP retransmits those
        drops are not our data (likely frames for other stations; no idle baseline taken), so
        hypothesis 2 (overruns) has no support either. `event_rx_pool`/`event_oom_late` look like
        shifted 16-bit fields, not counts.
      - **First-auth no-ack, with `debug_level` 0x1860/0x3860 (`dmesg-authdbg*.txt`, AP redacted):**
        *hypothesis A is wrong*: `REMAIN_ON_CHANNEL_COMPLETE_EVENT_ID` arrives ~1 ms before the first
        auth. Each auth gets `tx status ... failures 10 rate 0x15 status 0x3` (0x15 = 1 Mbit/s,
        status 3 = TX_RETRY_EXCEEDED): the firmware sent it 10x and heard no ack, 3 tries ~12 ms apart.
        The only firmware-command differences between the failed first and the working second attempt
        (`authdbg2`, supplicant restarted after the timeout so the retry is immediate): (1) **TX
        power**: at join `BSS_CHANGED_TXPOWER` sends `dot11_cur_tx_pwr 20` (ACX 0x3D, value x10);
        after the failure `wl1271_op_config` pushes `hw->conf.power_level`, **always 0 for this
        chanctx driver**, as `dot11_cur_tx_pwr 0`, and the second join sends nothing (bss txpower is still
        20, so mac80211 reports no `BSS_CHANGED_TXPOWER`), so **every working link so far ran at
        0 dBm**; (2) rate policy basic/full 0x3 vs 0x1 (both include 1 Mbit/s).
        `authdbg3`: fresh firmware boot, `iw set txpower fixed 0` before the supplicant: **no TX power
        ACX sent at all** (all values 0, no change) and the first auth still failed, so the firmware's
        *boot default* fails too; that default is unknown and may be as high as 20 dBm. **Untested:
        an explicit low value sent after the firmware boot (e.g. `fixed 100` = 1 dBm) before the
        first auth.** The sweep while associated (0-25 dBm, `txpower-sweep.txt`) fell in a lossy
        stretch: 30-65 % loss at every level, so it says nothing.
      - Second bug found either way: `wlcore` resets the firmware TX power to 0 dBm on every
        `op_config` call after an idle change (`wl12xx_config_vif` compares `hw->conf.power_level`,
        which mac80211 no longer maintains for chanctx drivers). So today's 8-17 Mbit/s were at 0 dBm.
      - `wl1271_op_config`/`BSS_CHANGED_TXPOWER` paths: `wlcore/main.c` ~3155-3192 and ~4698.
      - Script fix after the session: `authdbg` now redacts the AP MAC also when association fails
        (it used `iw link`, empty then).
   4a. **Next, in order:**
      1. **Done (off the phone, 2026-12-19 ~14:45): Harmattan ran at 20 dBm too, so "20 dBm is too
         much for this radio" is unlikely; the TX power lead is weaker than it looked.** Sources: the
         Harmattan root in `backups/n9-20261216-200141/emmc/mmcblk0p2.img` (read with `debugfs`, no
         mount); `wl1271-cal`, `wlancond` and their disassembly copied to `build/wifi/harmattan/`
         (git-ignored, Nokia's binaries: never commit or publish).
         - **What stock sent:** gconf `/system/osso/connectivity/IAP/wlan_tx_power` defaults to **8**;
           `wlancond` maps 8 -> nl80211 2000 mBm (20 dBm), 4 -> 1000 (10 dBm), and 1300 (13 dBm) while
           a cellular call is up ("Reduced power level"). 2.6.32 mac80211 -> `conf->power_level` 20 ->
           Nokia's `wl1271_op_config` -> `dot11_cur_tx_pwr 200` to firmware 6.1. Same nominal level as
           our failing first auth, and stock got ~8 Mbit/s. The same request goes to `wlcore` as
           `dot11_cur_tx_pwr` = dBm x 10, 0-25 dBm accepted (both drivers, `acx.c`).
         - **Where the real ceiling is: the NVS.** FEM entry 0 is all zero; this phone uses entry 1
           (`tx_bip_fem_auto_detect` 0, manufacturer 1): per-rate limits normal `29 31 34 38 38 37`,
           extreme `22 29 30 32 36 37`; per-channel 11b all 80, OFDM all 80 except ch 13 = 36; BIP
           ref PD voltage 473, ref power 128. Read as TI's 0.5 dBm steps (inferred from TI INI files,
           not checked against a datasheet), the chip tops out at ~14.5-19 dBm per rate group, so a
           20 dBm request is capped by the NVS either way. The firmware 6.3 boot default for
           `DOT11_CUR_TX_PWR` stays unknown (no TI notes on hand); it is bounded by the same NVS limits.
         - **`wl1271-cal` also edits the NVS before pushing it, but not for us.** For RM-696 it clamps
           the per-channel limits of 2.4 GHz ch 1 and 11 (OFDM to 36, 11b to 96, both FEM entries;
           NVS offsets 566/576/580/590 and 632/642/646/656) and five 5 GHz edge channels, **only when
           the operator's country (MCC via CSD) is CA CO DO GD GT GU MX PA PR TW US UZ, or "00"** (no
           SIM/MCC: world domain). With a European SIM stock pushed the CAL NVS unchanged, which is what
           `scripts/wifi-nvs.py` gives us. Even when applied, OFDM 36 trims ~1 dB from ch 1/11. Not a
           suspect for the no-ack; recorded so nobody chases it again. `wl1271-cal` also pushes a
           regulatory domain from the MCC (we run with the world default).
         - (Before session 4, which ruled TX power out, item 2:) the TX power test in step 2 is still worth one pass (it is cheap), but expect it may not
           separate "power" from "first attempt after a firmware boot/channel tune". Next suspects if
           low power fails too: the 6.3 firmware's per-channel RF calibration on the first tune (stock
           6.1 joined with `JOIN_EVENT_COMPLETE` waits, mainline's role start doesn't wait), and the
           rate policy difference (basic 0x3 vs 0x1).
      2. **Done: session 4 (2026-12-19 ~16:00-16:20, v30, `build/hw/wifi-20261219-160139/`).** The slow
         state was there from the start (connect: 0.73 Mbit/s down, 12.4 up, 10 % ping loss); the PC
         lost 0 of 110 pings to the hotspot during both coexab and btab.
         - **Slow download: cause found, fixed.** All iperf3 -R, same association state, minutes apart:
           coex on/off/on 1.05 / **21.4** / 0.94 (`coexab`); BT on/rfkill-blocked/on 1.15 / **24.2** /
           1.15 with nothing connected (`btab`); page scan off 1.50, **LE scan off 25.9**, page scan on
           with LE scan off 25.9, restored 1.50 (`btscan.txt`). LE scan duty: 30/60 ms (kernel default)
           1.20 and 10 % ping loss, 30/320 ms 15.0, **11.25/1280 ms 25.9 and 0 %**. The scan runs only
           while a bonded auto-connect LE device is away, the likely reason earlier sessions varied.
           Fix: `rootfs/overlay/etc/bluetooth/main.conf`, `[LE] ScanIntervalAutoConnect=2048`,
           `ScanWindowAutoConnect=18`; btmon shows BlueZ using it, 23.9 Mbit/s after a bluetooth
           restart. Coex stays on (BT audio needs it). The Free3-R clicker still connects in a few
           seconds (owner). Not measured: Wi-Fi during A2DP.
         - **First auth: power and coex ruled out.** `txauth`, module reload before each: 2000 and 100
           mBm (ACX 20 and 1 seen in the log), each with coex on and off: 4/4 first auths no-ack (one run
           per variant; 1000/1500 and the repeats skipped since both ends failed). Retry ~3.5 s later is
           acked at once, same frame, rate 0x15 and channel. Between them: role stop, power ACX 0, two
           scans, role start with session 2. A scan before the first connect does not help.
         - **Bluetooth power key:** a Free3-R clicker press powered Debian off at 14:54 UTC. The old rule
           (`71-`, `TAG-="power-switch"`) never worked: it changes udev's database, but the event still
           carries CURRENT_TAGS. Now `rootfs/overlay/etc/udev/rules.d/70-power-switch.rules` overrides
           systemd's file and skips Bluetooth. Tested with a fake uhid power key
           (`build/uhidtest/uhidtest3.c`): logind watched it before, not after;
           confirmed with the real Free3-R (has KEY_POWER, no power-switch tag, not watched).
         - New `wifi-test.sh` stages: `txauth`, `coexab`, `btab`.
      3. **Done: first-auth no-ack found and fixed (session 5, `build/hw/wifi-20261219-162521/`, hotspot ch 1).**
         - **Cause:** the wl127x firmware (6.3.10.0.142) hears no acks in the first session after it boots,
           whichever role that is. Nokia's driver always ran `wl1271_dummy_join()` (BSSID
           `0b:ad:de:ad:be:ef`, reference tree `wl1271/main.c` 1264, 1430) before the real join, so stock
           never hit it. Why the firmware does this is not known.
         - **Proof** (`firstjoin` stage, experimental `wlcore.ko` from `build/dbg-wlcore-first-join.patch`,
           one fresh firmware boot each): acked with a throwaway STA role 2/2 and device role 2/2; not acked in
           the control 0/2, with a 1 s wait after the role start 0/1, with only the session id starting at
           2 0/2. ELP is not it either (the `txauth` runs of session 4 kept the chip awake, 0037).
         - **Fix, 0038** `wifi: wlcore: Use up the first session of the wl127x firmware`: quirk
           `WLCORE_QUIRK_THROWAWAY_FIRST_ROLE`, only for chip id 127x PG20 (the only one tested), STA only.
         - 0036/0037: the TX power fixes; links now run at 20 dBm (capped by the NVS).
      4. **Done: pass session (same session, v32 modules).** `txauth` 3/3 `first=acked`; stress: link
         down/up 3 s twice, module reload 0 s twice, 0 % loss; iperf3 20.3 up / 22.1 down (v31: 21.0 /
         20.9; at 0 dBm it was 12 / 24-26); phone 0/20 pings lost, PC 0/40; no errors in dmesg.
   **Off-phone findings (2026-12-19), what the code and the session-2 logs say:**
   - **The 2.1 s RTT is not periodic stalls.** In `ping-phone-side-by-side.txt`, pings 1-5 answer
     together (RTT 2119, 1613, 1103, 593, 83 ms at 0.5 s spacing): one hold-up at the start, the
     length of two ARP retries, so neighbour resolution waiting on lost replies. After that: 2/60 lost,
     one 116 ms. Session 2's 1040 ms max at 1 s spacing fits the same pattern. **The problem is
     steady downlink frame loss, not latency.**
   - **The loss is after the chip ACKs the frames, most likely.** iperf3 -R server side: cwnd stuck at
     2.83-7 KB (2-5 segments), 9-24 retransmits a second at ~90 data packets/s (~15-20 % of full-size
     frames lost), while the phone keeps receiving at MCS 7 65 Mbit/s at -42..-47 dBm. If the radio
     missed the frames, the hotspot would retry at the MAC level and its rate control would step down
     from MCS 7. Data loss that TCP sees, at a steady top rate, means frames were ACKed (or
     block-ACKed) and then lost in the firmware, the driver or mac80211's reorder buffer. Small ping
     frames lose less (3 %) than 1500-byte ones, which points the same way: larger bursts, aggregated.
   - IRQ path is sound: GPIO 42 level-high gives a threaded oneshot IRQ (`wlcore/main.c` 6588-6609).
     The thread loops up to `WL1271_IRQ_MAX_LOOPS` while the firmware status shows work. A missed
     interrupt is not possible with a level IRQ and oneshot. ~220 IRQs/s at 1 Mbit/s is not load.
     SDIO 25 MHz 4-bit carries 11.7 Mbit/s up, so the bus is not the limit. wl12xx sets no
     RX-related quirk for wl127x (`wl12xx/main.c` 634-660); `rx_block_num` 70, 8 RX descriptors.
   - **Nokia's `wl1271` (Harmattan, reference tree `drivers/net/wireless/ti/wl1271`) vs `wl12xx`:**
     same RX conf (`irq_timeout` 600, thresholds), same SG state (protective), same BA RX window (8,
     `max_rx_aggregation_subframes`), ampdu 8K/8 us. Differences: (1) mainline advertises **RX STBC**
     (`wl12xx_ht_cap`, `1 << IEEE80211_HT_CAP_RX_STBC_SHIFT`), Nokia only GF + SGI20; (2) mainline
     sends **FM coexistence** config at init (`wlcore/init.c` 347, `fm_coex.enable = true`), Nokia
     never did; (3) mainline's SG parameter table is the 6.3 one (different BT ACL windows);
     (4) Nokia's join waited for `JOIN_EVENT_COMPLETE` (`wl1271/cmd.c` 301), mainline's
     role start and ROC never wait (below); (5) Nokia's firmware 6.1 can refuse BA sessions
     (`BA_SESSION_RX_CONSTRAINT`). Whether Harmattan's 8 Mbit/s ran with RX aggregation is not
     known. The reference port measured power, never throughput, on `wlcore`; it left `wlcore` for
     idle current (NOTES.md "WLAN: Nokia's driver and stock's firmware"), not for speed.
   - Leste 0060 has the same `&mmc3` node as ours (and as the reference port): nothing new for Wi-Fi.
   - NVS/ref clock: DT `ref-clock-frequency = <38400000>` without xtal = `WL12XX_REFCLOCK_38` (2),
     matching the NVS's 0x02; the NVS is this phone's own CAL data, as stock used. Not a suspect.
   - Bluetooth: `bluetooth.service` is enabled on the rootfs, so BlueZ powers the controller (page
     scan) whenever `hci_nokia` probes; the WL1271's soft-gemini coexistence is on by default.
   **Ranked hypotheses for the slow download, each with its `rxdiag` variant** (**settled in session 4:
   it was number 4, BT coexistence serving BlueZ's LE scan; 1-3 and 5 are not the cause. The "lost
   after the ACK" reasoning above was wrong.**):
   1. *RX aggregation (A-MPDU/BA) frames lost after the block-ACK*: firmware 6.3 on a PG 3.1 wl127x
      dropping frames from aggregates, or mac80211 dropping late frames as "older than the window"
      (not counted in `iw`'s rx drop misc). Test: `noht` (`disable_ht=1`: no aggregation at all,
      54 Mbit/s legacy) and `noampdu` (`ampdu_factor=0`, still aggregates). **Settled if** `noht`
      downloads several Mbit/s with few retransmits. Fix then: refuse RX BA sessions in `wl12xx`
      (a quirk, or `ba_support` off for wl127x), keeping HT rates.
   2. *Chip RX memory overruns or decrypt failures*: `rxdiag` records fw_stats deltas for every
      variant (`rx_out_of_mem`, `rx_hdr_overflow`, `isr_rx_mem_overflow`, `event_rx_mem_empty`,
      `aes_decrypt_fail`, `rx_dropped`, `rx_fcs_err`, ...). Non-zero overflow counters point at the
      host draining too slowly (fix: `rx_block_num`/mem conf, IRQ thread priority);
      `aes_decrypt_fail` at the key or PN path.
   3. *RX STBC*: the hotspot may send STBC to us because we advertise it; Nokia never did. Test:
      `nostbc` (`rx_stbc=0`). Fix then: drop the bit for wl127x.
   4. *BT coexistence*: the chip yields air time to a powered Bluetooth controller. Less likely
      (air loss would pull the rate down), cheap to rule out: `coexoff` (`bt_coex_state` 0) and
      `btblock` (Bluetooth rfkill-blocked, coex on).
   5. *FM coexistence config* changing the PLL: only testable with a module rebuild (`fm_coex.enable
      = false`); only if 1-4 are all negative.
   `base` and `base2` bracket the run (same config before and after), so drift shows.
   **Hypothesis A, the first-auth no-ack (WRONG, session 3: the ROC-complete event comes before the
   auth, so waiting for it fixes nothing; kept for the code references).** mac80211 tells the driver the BSSID (`wlcore_set_bssid` ->
   `wl12xx_cmd_role_start_sta`), then inserts the station (`wl12xx_update_sta_state` -> `wl12xx_roc`
   on the STA role), then sends the auth frame (`net/mac80211/mlme.c` `ieee80211_prep_connection`
   ~9840-9851). `wl12xx_cmd_roc` returns once the command is accepted; the firmware raises
   `REMAIN_ON_CHANNEL_COMPLETE_EVENT_ID` when it is actually on the channel, and wl12xx only calls
   `wlcore_event_roc_complete()` for it, which acts only for a mac80211 remain-on-channel
   (`wl->roc_vif`). `wl12xx_wait_for_event` implements only ROLE_STOP and PEER_REMOVE. `wlcore` has no
   `mgd_prepare_tx`. So the auth goes out before the radio is on the channel. Nokia's driver waited
   for `JOIN_EVENT_COMPLETE`. Why only the first attempt after a firmware boot: probably the first
   tune on that channel after boot also calibrates, which takes longer than the 3 tries (~70 ms).
   The 60-80 s gap after a reload is wpa_supplicant's temporary disable after the failed auth.
   Test: `authdbg` logs, with timestamps, `cmd role start sta`, `cmd roc`, the
   `REMAIN_ON_CHANNEL_COMPLETE_EVENT_ID` event, `send auth` and each `tx status ... failures N
   status 0x..`. **Settled if** the auth TX statuses fail before the ROC-complete event. Fix then:
   wait for `REMAIN_ON_CHANNEL_COMPLETE_EVENT_ID` in `wl12xx_roc` for the STA role (add it to
   `wl12xx_wait_for_event`, ~1-2 s timeout), or implement `mgd_prepare_tx`.
   5. Optional, in the pass session: 5 GHz connect (hotspot on a non-DFS 5 GHz channel 36-48, connect stage
      only; 802.11a, so up to 54 Mbit/s).
   6. **Task 4 of the plan**, after the pass session: HANDOFF, whole-branch review, merge `n9-wifi`
      into `main` after the owner's OK. The owner may also choose to merge earlier, since Wi-Fi
      already works. The branch now also carries two rootfs fixes (BlueZ scan, power-switch rule).
   Session details follow.
   **Session 1 (~12:52-13:08, v30):**
   Results in `build/hw/wifi-20261219-125225/` (`summary.txt`; stages run one by one, not `all`).
   - probe: PG 3.1, fuse MAC present -> `wlan0` = `64:7b:d4:ef:de:01` (Nokia OUI; Review Focus 1 does not
     fire), firmware Rev 6.3.10.0.142, NVS in `updates/` = host's, wlan IRQ quiet with the link down.
   - connect: owner's phone hotspot, WPA2-PSK only, 2.4 GHz ch 6 (2437 MHz), -49 dBm. First run: no
     association in 30 s, and the kernel log shows **no auth attempt at all** in that run; a debug run
     (`wpa_supplicant -dd -f /run/wpa.log`) then had one `authentication ... timed out` (3/3 tries in
     ~80 ms) followed by a clean auth/assoc/4-way handshake; the rerun of the stage associated in 3 s.
     DHCP ok; ping loss 10 % (2/20, one RTT 133 ms); later 30 pings each with power save on and off:
     6.7 % both, station dump `tx failed 0`, rx MCS 7 65 Mbit/s. iperf3 skipped (host not on the hotspot).
   - stress: link down/up 15 s and 7 s, module reload 7 s and 8 s, all re-associated; the 100 % ping loss
     after reloads was the script (DHCP after the pings), fixed.
   - idle (bq24153 high-impedance, owner's OK): 160.9 mA associated, 167.6 mA Wi-Fi unloaded: Wi-Fi idle
     cost is within noise (reference port's ~120 mA was likely the whole system, not Wi-Fi).
   - scans also show 5 GHz BSSes (5500, 5580 MHz): this phone's NVS has `dual_mode_select = 1`, so
     `wlcore` enables 11a (802.11a only, no 11n on 5 GHz). **WPA3 is impossible**: `wlcore` drops
     AES-CMAC for every `wl12` family chip (`wlcore/main.c` ~2432), so no PMF, so no SAE; WPA2/WPA3
     transition networks work only with PMF optional on the AP.
   - script bugs found and fixed (5bf59f4, not yet run on the phone): `ssh -n` (ssh ate the piped answer
     to the charger prompt), DHCP before pings after a reload, leak-check label contained `psk=`.
   - `wpa_passphrase` config has no `ctrl_interface`, so `wpa_cli` cannot reach the supplicant; use `iw`
     or a `-dd -f /run/...` log. The host has Wi-Fi (`wlp8s0`) and could join the hotspot for iperf3
     and as a reference pinger.
   **Session 2 (~13:14-13:35, `build/hw/wifi-20261219-131436/`, cold boot, `all --keep` with the
   fixed script, host `wlp8s0` on the same hotspot):** probe pass; connect 14 s; ping 5 %; iperf3 up
   11.7 Mbit/s, **down 1.15 Mbit/s**; down/up re-associated in 7 s both but pings 60 %/80 % lost;
   **both reloads failed to associate in 30 s**; idle 184.9 mA associated, 169.0 mA off. Then by hand:
   - side by side 60 pings to the hotspot: host 0 % (max 15 ms), phone 2/60 lost, RTT up to 2.1 s
     (`ping-{pc,phone}-side-by-side.txt`): **the loss is on the phone side**, not the hotspot;
   - iperf3 -R 10 s: 944 Kbit/s PS on, 839 Kbit/s PS off, ~2200 wlan IRQs per run (IRQ 184, GPIO 42,
     Level); `mmc2` ios 25 MHz, 4-bit, legacy timing; CPU not saturated; rx MCS 7, -47 dBm avg;
   - `dmesg-full.txt` (AP MAC redacted): **every link-up/reload starts with an auth that times out**,
     3 tries 12-30 ms apart (fast retries = TX status "no ack", not a missed response), the second
     attempt works; after a reload the next attempt came only after 60-80 s (supplicant rescan
     backoff), which is what failed the stress stage.
   Owner asked whether it is just the old chip: not likely, Harmattan did ~1 MB/s on the same phone
   and upload here is 10x download. Hypotheses to check **off the phone** first: RX/IRQ path in
   `wlcore` (late interrupt -> 2 s RTT; level IRQ handling, `WLCORE_QUIRK_*`, SDIO block size/
   `rx_mem_block`), firmware 6.3 vs Nokia's 6.1 with `wl1271`, board/NVS settings (ref clock in
   general_params = 0x02, `clk_valid_on_wakeup`), what the reference port changed besides the idle
   current, Leste's N9 WLAN patch 0060. First-auth no-ack may be the same root cause (first TX after
   join before the channel/ROC settles). Then a short session; then Task 4 (review, merge with OK).
   Before the session (kept for reference):
   Design `docs/superpowers/specs/2026-12-19-n9-wifi-design.md`, plan `docs/superpowers/plans/2026-12-19-n9-wifi.md`;
   ledger (rulings) in `.superpowers/sdd/2026-12-19-n9-wifi/progress.md` (git-ignored; delete after
   the final review). Built: kernel **v30** (patch 0035, `CONFIG_WLCORE/WLCORE_SDIO/WL12XX=m` pinned;
   dtbs_check no new warnings, checkpatch only Signed-off-by), `scripts/wifi-nvs.py` +
   `scripts/test_wifi_nvs.py` (run `python3 -I scripts/test_wifi_nvs.py`; 8 pass), NFS root packages +
   NVS in `updates/`, `scripts/wifi-test.sh [--keep] [probe|connect|stress|idle|all]`, `--summary DIR`.
   **Next session (owner present, phone charged, USB on):** arm `build/reference/wait-nolo.sh
   build/zImage-n9-v30`, cold start, wait for SSH, `scripts/wifi-test.sh all` (~12 min). At the prompt the
   owner runs on the phone, over their own SSH, `(umask 077; wpa_passphrase 'SSID' | grep -v '#psk'
   >/run/n9-wifi.conf)` and types the password. The idle stage asks whether to put the bq24153 in
   high-impedance mode (no charging) for the 6 min gauge measurement; with USB charging the gauge only
   reads net charge current. Probe failure: save `dmesg`, power off, stop (no blind retries). Zero OUI
   MAC: finish the other stages, fix later with `wifi-nvs.py --mac` (BD_ADDR + 1). After the session:
   power off, stop the catcher, `grep -rl 'psk=' build/hw/wifi-*` empty, then plan Task 4 (HANDOFF,
   whole-branch review, merge after the owner's OK). Rulings taken while building:
   - config in `/run` (phone RAM), not `/etc/wpa_supplicant/`: the NFS root is the host's disk and
     `wpa_passphrase` writes the plaintext as a `#psk` comment; retyped each boot;
   - the script starts `wpa_supplicant -B` itself; DHCP via busybox `udhcpc` with its own `/run` script:
     address only, no default route, no DNS (USB/NFS routing untouched);
   - PG version (fuse MAC) logged by a reload with `wlcore debug_level=0x40004` + `dyndbg=+p`;
   - plan fixes: host has no `dtc` (use `build/kernel/scripts/dtc/dtc`, grep `"ti,wl1271"` exactly:
     the Bluetooth node matches otherwise); pad comments shortened for checkpatch; stock
     `board-rm696-peripherals.c` is not under `external/`, pads cross-checked against a mainline board
     with the same six pads in mode 3; `build/dtcheck` needs `olddefconfig </dev/null` before
     `CHECK_DTBS` (syncconfig hangs otherwise).
   Decisions (owner, 2026-12-19): mainline driver,
   power measured and recorded only (tuning goes to the suspend phase), the owner types the Wi-Fi
   password on the phone (`wpa_passphrase`), nothing of it on the host or in logs. Recon findings:
   - the chip is on DT `&mmc3` (SDIO, pads mode 3; Harmattan called the host `mmc1`); mainline has
     only `vwlan_fixed` (GPIO 35) and `wlan_pins` (GPIO 42); the reference port's
     `omap3-n9.dts` lines 485-531 have the full node (1.8 V VWLAN, 70 ms startup, level-high IRQ);
   - the reference port tried `wlcore` + linux-firmware 6.3 and measured **~120 mA idle** (stock ~10 mA),
     then switched to Nokia's out-of-tree `wl1271` (`arch/arm/configs/rm696.config`): expect high
     idle drain, record it;
   - CAL (`backups/.../onenand/mtd1-config.nanddump`) has `wlan-nvs-t1` twice (versions 0 and 1,
     identical, at 0xf780 and 0x10800): header `ConF`, u8 hdr ver 2, u8 version, u16 flags, name[16],
     u32 len (912 = the size `wlcore` accepts), u32 data CRC, u32 header CRC (over bytes 0-31), data at
     +36; **CRC-32 reflected, init 0, no final xor** (not zlib's). It differs from stock's generic
     `wl1271-nvs.bin` in 385 bytes;
   - **its MAC bytes are zero** (NVS 3-6, 10-11), so `wlcore` falls back to the chip's fuse MAC + 1,
     present only on WL127x PG >= 3.1; otherwise `wlan0` gets `00:00:00:00:00:01`. Fix if so: write
     BD_ADDR + 1 into the NVS (plan Review Focus 1). CAL's `WLAN_ID`/`BT_ID` entries are pointers in
     an index, not MAC addresses.
1b. **Bluetooth: Stages 1 and 2 done** (branch `n9-bluetooth`). Left, in order:
   - ~~finish the v27 check~~: done 2026-12-19 (session 9, all tests pass; 0023/0029 "Tested on" and the
     cover letter updated, `kernel/upstream/` rebuilt, `check-task6.sh` exit 0). The phone is off.
   - ~~merge `n9-bluetooth` into `main`~~: done 2026-12-19 (fast-forward, owner's go-ahead). Stage 2 ledger
     and the `build/upstream-wt` worktree deleted; branches `upstream-bt` / `upstream-serial` in
     `external/linux` kept until the series is sent.
   - deferred review minors (none blocking; fix before sending or note them):
     - rfkill set during a recovery is not honoured;
     - a Hardware Error during a failed first power-on leaves the index unannounced;
     - the hci_sync comment overstates the quirk (`is_advertising_allowed()` still reads
       `le_states`), it warns on every power-on, and it also swallows -ETIMEDOUT;
     - `omap8250_restore_regs()` keeps the old MCR-before-EFR order (moot on the N9: UART2 never
       suspends while open);
     - powering off a wedged adapter powers it back on after the recovery;
     - pre-existing runtime-PM refs held across an unbind while host-wakeup is high;
     - a failed recovery needs `hciconfig hci0 up` (now stated in the cover letter);
   - **the whole-branch review**: done 2026-12-19 (fixes in v27, on hardware in session 9);
   - **Upstreaming deferred (owner, 2026-12-19): nothing is sent until everything on the N9 works.**
     The series stays in `kernel/upstream/` (rebuild with `sh scripts/upstream-series.sh`). When the
     owner calls it, before sending (all of it, plus 0001-0004 in item 7, in one upstream phase):
     - rebase onto `bluetooth-next` / `tty-next` (not a Linus tag) and re-test on the phone;
     - fix three of the review minors above (hci_sync comment, rfkill during recovery, power-off of a
       wedged adapter powers it back on); list the rest in the cover letter;
     - `Fixes:` tags for patch 2 (MGMT race) and the serial patch;
     - BlueZ `mgmt-tester` in a VM for patch 2 (it changes every LE pairing);
     - AI disclosure per `Documentation/process/generated-content.rst` (cover letter + a line per
       changelog). **No Co-authored-by / Co-developed-by** (needs a Signed-off-by an AI can't give;
       `coding-assistants.rst`: AI must not add Signed-off-by). The owner adds their own
       `Signed-off-by` and must be able to defend every line: walk them through each patch first;
     - credit zsavajji in the changelogs of the patches based on their findings;
     - send with `b4` (`b4 send --web-auth`, no SMTP needed; `--reflect` dry run first):
       `kernel/upstream/bluetooth/` to linux-bluetooth (To/Cc in the headers), `kernel/upstream/serial/`
       to linux-serial (Greg KH, Jiri Slaby; Cc linux-omap, linux-kernel);
   - keep booting the debug image (**`v27-dbg`** now; `build/build-dbg.sh` names it by `TAG`, default
     v27) with the crash catcher in Bluetooth sessions (item (a) below);
   - then **Wi-Fi** (item 1a: design and plan written 2026-12-19).
   History of the Bluetooth work, oldest first (design
   `docs/superpowers/specs/2026-12-17-n9-bluetooth-design.md`, plan
   `docs/superpowers/plans/2026-12-17-n9-bluetooth.md`, executed **inline**
   (superpowers:executing-plans). Ledger with every ruling:
   `.superpowers/sdd/2026-12-17-n9-bluetooth/progress.md` (gitignored; read it first: Tasks 1-4
   have `complete` lines, plus the RX-fix entry and its v20 hardware plan; resume with that plan, then Task 5). Stage 1 = v18:
   - **Done, Task 1** (`2ecf020`): `scripts/build-rootfs.sh firmware` (installed in
     `/srv/n9-rootfs`), packages, user `n9`, `/etc/locale.conf`, WirePlumber no-seat conf,
     `scripts/bt-test.sh`. Also fixed: rootfs tarballs packed every file as root:root (cp -a of the
     overlay chowned the rootfs root to the host user).
   - **Done, Task 2** (`d2181cf`, hardware 22:16-22:23): live root updated, PipeWire/WirePlumber
     active as `n9`; **ver_id 0xd1**; plain file = HCI Reset timeout, LE file = LE states short.
     See the 22:16 entry in Current state.
   - **Done, Task 3** (`7696b78`): patches **0023** (firmware by chip version + MODULE_FIRMWARE
     for all four files) and **0024** (`HCI_QUIRK_BROKEN_LE_STATES` with the LE firmware);
     LOCAL OneNAND is now **0025**; `CONFIG_UHID=m`. Build, `W=1`, check-config clean; checkpatch
     only the missing Signed-off-by. Images `build/zImage-n9-v18`, `-v18-rescue`; v18 modules
     already installed in `/srv/n9-rootfs`. **Not booted yet.**
   - **Done, Task 4** (hardware 22:44-22:58, see Current state): v19 (core patch 0024), adapter
     up, paired with the PC, Review Focus 1, 2, 4 passed with runtime PM held on.
   - **Done, RX fix: v20** (hardware 23:04-23:08, see Current state; Stage 2 rows pulled forward): 0026 `serial: 8250_omap:
     Raise RTS only after enabling autoRTS` (the MCR write came before the LCR 0xbf / EFR access,
     so the chip's first characters met parity + 2 stop bits), 0027 `Bluetooth: hci_nokia:
     Toggle only RTS on runtime suspend and resume`; LOCAL = 0028. (The spec's "autoRTS only if
     RTS rose after flow control" row is already fixed in 7.4: `restore_regs` re-applies mctrl
     last.) Images `build/zImage-n9-v20`, `-v20-rescue`; modules in `/srv/n9-rootfs`.
   - **Task 5 session A partly done** on v20 (see the 23:12 entry in Current state).
   - **Done, wedge-unload fix: v21** (2026-12-18, off the phone, **not booted yet**): patch
     **0028** `Bluetooth: hci_nokia: Bound the wait for the UART to drain`: `nokia_dequeue()`
     waits at most 1 s (`NOKIA_TX_DRAIN_TIMEOUT`) instead of forever, and `nokia_close()` flushes
     the UART TX buffer (else `serdev_device_close()` waits the port's 30 s `closing_wait` on a
     chip that never raises CTS). LOCAL = **0029**. Build, `W=1`, checkpatch (only Signed-off-by)
     clean. Images `build/zImage-n9-v21`, `-v21-rescue`; modules in `/srv/n9-rootfs`. The commit
     has no "Tested on" line yet: add it after the hardware check. Hardware check: if the chip
     wedges, `modprobe -r hci_nokia` returns within seconds (no D state) and the re-probe brings
     `hci0` back. Automatic recovery (`HCI_QUIRK_NON_PERSISTENT_SETUP`
     + `hdev->reset` on command timeout) goes into the Stage 2 plan.
   - **Done, session A on v21** (2026-12-18, see Current state): GATT read, OBEX phone->host,
     PAN pass; HoG not done (harness); no wedge.
   - **Done, session B on v21** (2026-12-18, see Current state): classic HID, LE HID (HoG),
     A2DP (speaker), HFP signalling pass, 0 errors, no wedge. Open from Task 5 (none blocking):
     MOMENTUM 4 A2DP (headphones refused pairing; retry with the owner's other devices' Bluetooth
     off), a Bluetooth mouse, Finding 1 (LE `pair` vs Security Request) for upstream.
   - **Done, Task 6** (2026-12-18): Stage 1 summary in Current state; Stage 2 re-planned with
     the owner in `docs/superpowers/plans/2026-12-18-n9-bluetooth-stage2.md`. Scope: automatic
     wedge recovery (`hdev->reset` -> `hci_reset_dev()`, `hw_error` sets `HCI_SETUP`, the
     `btnxpuart` pattern), Finding 1, a stress run, the owner's BLE-only clicker,
     reference-port fixes only where a log shows the symptom, and an upstream series (not sent).
     Stage 3 (power) deferred to the suspend phase (owner). **Next: the owner reviews that plan,
     then its Task 1 (kernel v22).** Same branch `n9-bluetooth`; whole-branch review at the end
     of Stage 2. Stage 2 inputs from Task 5: automatic wedge recovery (`HCI_QUIRK_NON_PERSISTENT_SETUP`
     + `hdev->reset`), Finding 1, 0028's wedge path still to see on hardware, A2DP already clean at
     3.69 Mbaud (so the "UART2 without DMA" row may not be needed).
   - **Stage 2 approved by the owner (2026-12-18); Task 1 done:** kernel v22 = v21 + **0029**
     `Bluetooth: hci_nokia: Recover from a controller that stopped answering` (`hdev->reset` ->
     `hci_reset_dev()`; `hdev->hw_error` sets `HCI_SETUP`; `nokia_setup()` clears it only after a
     recovery; no reset while `HCI_INIT` or a recovery is pending). LOCAL = **0030**.
   - **Done, Task 2** (hardware session 1, see Current state): recovery passes; 0028 fixed (flow
     control off in `nokia_close()`) -> **kernel v23** (`build/zImage-n9-v23`, `-v23-rescue`; modules in
     `/srv/n9-rootfs`); "Tested on" lines in 0028 and 0029. **Next: Task 3** (off the phone): read
     `pair_device()` / `hci_conn_security()` / `smp_conn_security()` against the failing run (an LE
     connection already in progress when Pair Device arrives) and the btmon MGMT trace; fix in the
     kernel (kernel **v24**, patch 0030, LOCAL 0031) or write it up for BlueZ. Then Task 4 (session 2:
     clicker, Finding 1 check, stress; boot the newest image). Ledger:
     `.superpowers/sdd/2026-12-18-n9-bluetooth-stage2/progress.md`.
   - **Done, Task 3** (off the phone): **Finding 1 is a kernel bug**. btmon (17:46:15): bluetoothd's
     auto-connect (Add Device) made the LE link; Pair Device came 43 ms after LE Connection Complete,
     while LE Read Remote Used Features was still pending, so the hcon was in `BT_CONFIG` and
     `hci_connect_cfm()` had not created the L2CAP conn yet. `pair_device()` accepts `BT_CONFIG` (a
     BR/EDR rule) -> `smp_conn_security()` saw `l2cap_data == NULL` -> `return 1` -> Pair Device
     answered **Success after 2 ms**, nothing paired. Then L2CAP started SMP by itself, the User
     Confirmation Request met bluetoothd with no bonding in flight (no agent) -> negative reply ->
     Auth Failed 0x05. Not fixed in bluetooth-next (`pair_device()` identical). Fix, patch **0030**
     `Bluetooth: MGMT: Pair an LE link only once L2CAP is set up`: `pair_device()` calls
     `hci_conn_security()` at once only for `BT_CONNECTED` or a BR/EDR link in `BT_CONFIG`; a new LE
     `connect_cfm_cb` (`le_pairing_connect_cb`) calls it after L2CAP is up (central: SMP already
     running, a no-op; peripheral: sends the Security Request; sufficient: completes). Build, `W=1`,
     checkpatch (only Signed-off-by) clean. **Kernel v24** (`build/zImage-n9-v24`, `-v24-rescue`);
     modules in `/srv/n9-rootfs`. Regression check the owner can run on a host: BlueZ `mgmt-tester`
     "Pair Device - LE *" (they cover the fresh-link path; none covers this race). The other
     Auth Failed lines in that btmon capture are a different device (an LE MIDI device's own
     no-bonding pairing, no agent), not this bug. **Next: Task 4** (session 2 on v24): clicker,
     Finding 1 check (reproduce the race: `remove`, then `connect` / let auto-connect start, then
     `pair` at once; expect Pair Device to wait for SMP and bond), stress. Then add a "Tested on"
     line to 0030.
   - **Done, Task 4** (hardware session 2 on v24, see Current state): clicker pass, Finding 1 fix
     confirmed, stress pass (inquiry 95/100, power 12/12, OBEX 20 MB both ways, A2DP 10 min), a natural
     wedge recovered by 0029. The owner then ruled on two findings ("do both", see Task 5 below), then Task 5 (reference-port
     rows: the line-error row is now "seen"): (a) **a wedge during pure A2DP/ACL is never detected**
     (Review Focus 4 fails; candidate: 0028's TX-drain timeout calls `hci_reset_dev()`; not taken, see Task 5 below);
     (b) **UART fe/pe under sustained RX** at 3.69 Mbaud (payload intact; check whether LE links being
     up matters, and the reference port's RX handling). "Tested on" in 0030: done (v25). `scripts/bt-stress.sh` power mode should time the
     kernel side, not two `bluetoothctl` starts.
   - **Task 5 started (owner: "do both"), v25 built, not booted.** (a) Patch **0031**
     `Bluetooth: hci_nokia: Check a silent controller with a command`: the handoff's candidate (0028's
     drain timeout) would not fire: with CTS held the UART buffer fills, `hci_serdev` parks the skb in
     `hu->tx_skb` and never calls `dequeue` again; and a reset on silence alone would drop every link
     whenever a peer goes away (supervision timeout up to 40.9 s). Instead: each packet handed to the
     UART arms a 3 s delayed work (oldest deadline kept), any received byte cancels it; on expiry it
     queues HCI Read Local Version through `hci_cmd_sync_queue_once()`. A live chip answers at once; a
     stuck one lets it time out (2 s) and 0029 resets it: detection ~5 s. LOCAL = **0032**. (b) Reading:
     8250_omap's DMA IRQ path passes the LSR read at IRQ entry to `serial8250_rx_chars()` after the RX
     DMA flush, so error bits may belong to bytes DMA already took (fits "payload intact"); the reference
     port ran UART2 without DMA. Experiment image `build/zImage-n9-v25-nodma` (v25 zImage +
     `build/omap3-n9-nodma.dtb`, `dmas`/`dma-names` removed from `serial@4806c000`; not committed).
   - **Done, hardware session 3 on v25** (2026-12-18, see Current state): Review Focus 4 passes (0031
     detects a wedge during A2DP, ~5 s); fe/pe counted with and without DMA, only with an LE link up;
     **one kernel crash during an OBEX push, not reproduced, log lost**.
   - **Done, hardware session 4** (2026-12-18, see Current state): v25-nodma A2DP clean by ear; the crash
     not reproduced on v25-dbg (9 pushes, detectors silent); 0031 "Tested on" added (tree identical).
   - **Done, fe/pe/brk analysis off the phone (2026-12-18 ~22:30)**; copies of the poll logs, snoops and
     journals in `build/hw/root-copy/` (gitignored). Results:
     - **Baud is exact on both ends:** host 48 MHz/13 = 3 692 307; the LE firmware's last command
       `0xff36` (TI Update UART HCI Baudrate) sets the chip to 0x00385713 = 3 692 307. Not a divisor problem.
     - **Not LE events:** only 1 of 9 session-4 error windows has any LE HCI traffic; the rest is
       plain BR-ACL OBEX RX. "Only with an LE link up" (session 3) rests on 2 clean no-LE pushes at
       ~0.8 errors/push: not evidence either way.
     - **Not runtime-PM edges** at the poll's resolution (~1.2 s, not 0.5 s: CPU busy): 4/12 error
       intervals had a PM status change vs ~30 % of all busy intervals.
     - **The errors are real data loss, hidden by ERTM.** Each error tick lines up with an L2CAP ERTM
       **SREJ** from the phone (DMA boot: 7 of 8 ticks, in the same poll window; no-DMA: both ticks at 20:18:46.18 and 20:20:31.16).
       The OBEX push runs over L2CAP ERTM (FCS + retransmission), so sha256 always matched. With PIO
       the bad byte desyncs H4 (`Frame reassembly failed` x15 at 20:18:46, `brk` tick); with DMA the
       flags are lost (serdev ignores them), the byte stays in the frame, ERTM's FCS drops it (one
       reassembly failure at 20:32:12). Rate ~1 per 6 MB of RX. **Basic-mode channels (A2DP media,
       RFCOMM payload, HID) have no such cover**: a glitch or silent corruption there.
   - **Done, hardware session 5: the line errors come from runtime PM** (see Current state): 16 x 5 MB
     pushes alternating `serial0-0/power/control` `on`/`auto`: **`on` 0 line errors in 8, `auto` 7 in 8**
     (1 in 128 by chance). Two of the `auto` errors reached the stack (`ACL packet for unknown connection
     handle 192`; 13 x `Frame reassembly failed`).
   - **Reading done (2026-12-18 ~22:05, off the phone), hypothesis H1 (confirmed in session 6, H1b):** with
     autoRTS on, the OMAP UART ignores MCR RTS (8250_omap: "autoRTS is enabled when RTS is raised";
     Harmattan's `hci_h4p` keeps MCR RTS = 0 in operation and toggles only `EFR_RTS`). So the RTS pin
     changes at the EFR write, which is only reachable with LCR = 0xbf (parity on, stick parity 0,
     2 stop bits): **every RTS change, up or down, happens inside a frame-format window**. 0026 only
     shortened the up window to one write. The up path is safe (the chip waits for RTS). The **down
     path in runtime suspend is not**, if the chip is still sending then: (H1a) it lowered host-wakeup
     before its last bytes were on the wire, or (H1b) it raised host-wakeup again and started sending
     (RTS still up) while the suspend callback was already running. A byte whose parity/stop slot meets
     the window gets pe/fe (pe x4, fe, brk in session 5 fit LCR 0xbf). Harmattan (`hci_h4p` from
     nemomobile/kernel-adaptation-n950-n9, `core.c`) clears `EFR_RTS` only when `LSR` shows no data and
     TX empty, and retries from the RX tasklet after draining. Fix candidates once confirmed: runtime
     suspend returns `-EBUSY` while host-wakeup is high, plus an autosuspend delay so the trailing bytes
     land first (and far fewer RTS toggles per burst).
   - **Done, hardware session 6** (see Current state): **H1b confirmed** (all 6 line errors = the chip
     raising host-wakeup while the suspend callback runs; its RTS drop meets bytes on the wire), and
     **the OBEX crash caught**: SDMA read error at address 0 + L3 timeout -> `BUG_ON` in `omap3_l3_app_irq`.
   - **Done, RX fix: kernel v26** (2026-12-18 ~22:25, off the phone, **not booted**): **0032**
     `Bluetooth: hci_nokia: Don't lower RTS while the chip wakes the host` (the runtime suspend returns
     `-EBUSY` while host-wakeup is high), **0033** `Bluetooth: hci_nokia: Suspend the UART only after 100 ms
     of quiet` (autosuspend, 100 ms, set in probe so `power/autosuspend_delay_ms` sticks; `put_autosuspend`
     in `wakeup_handler()` and `nokia_dequeue()`); LOCAL = **0034**. Build, `W=1`, checkpatch (only
     Signed-off-by) clean. Images `build/zImage-n9-v26`, `-v26-rescue`, and **`build/zImage-n9-v26-dbg`**
     (v26 + the debug options + the uncommitted `build/dbg-l3-sdma-dump.patch`, applied only by
     `build/build-dbg.sh`: every active SDMA channel's registers are printed before the L3 `BUG_ON`). Modules
     of both in `/srv/n9-rootfs` (same `hci_nokia` srcversion 26775A4AF3F768FE098D019). No "Tested on" lines yet.
   - **Done, hardware session 7 on v26-dbg** (see Current state): 0 line errors under load, RTS 10-14
     changes per push, regressions pass; "Tested on" in 0032/0033. Also a udev rule so Bluetooth input
     devices are no power keys for logind (the phone powered off from one).
   - **Done, crash reading off the phone (2026-12-18 ~23:20), no root cause yet:**
     - Session 6's oops registers, against v26's `omap3_l3_app_irq` disassembly (same 0x134-byte function as
       v25): status (r6:r7) = `0x80000` = **bit 19 only** (`L3_STATUS_0_DMARDIA_RSP`, which the driver counts
       as a timeout, hence the `BUG_ON`); error log (r8:r9) = `0x84000300` = **MULTI** (bit 31) + code 4
       in-band + initiator 3 (SDMA_RD_4) + cmd 0. The print drops "Multiple Errors" because
       `u8 multi = error & L3_ERROR_LOG_MULTI` truncates bit 31 (small upstream bug). With cmd 0 too, the
       logged **address 0 is most likely not a real source address**: don't hunt for a channel with source 0.
     - An in-band error at an SDMA read port = the read's target answered with an error, typically a
       module not clocked or held in reset (TI, linux-omap 2012). SDMA reads from a peripheral here:
       UART2 RX (request 52), McSPI RX, MMC reads.
     - The worry "UART2's port can runtime-suspend while open" does not hold on reading:
       `serdev_device_open()` takes a runtime-PM reference on the serdev controller, whose parents
       (serial port -> serial ctrl -> `4806c000.serial`) stay active with it; serial0-0's own suspends
       (`hci_nokia`) touch only RTS. Not checked on hardware.
     - So the channel dump decides. The dump's `ccr` names the device by its request line (bits 0-4 plus
       19-20): UART2 TX 51 / RX 52; others in `omap3.dtsi` `dmas`.
   - **Done, hardware session 8** (see Current state): 56 pushes on v26-dbg, no crash (60 on v26); UART2's port
     never suspends while open.
   - **Next:** (a) **the crash** is not seen on v26: keep booting **v26-dbg** with the catcher in Bluetooth
     sessions; if it comes back, read `l3 dbg: chNN ...` in `/var/lib/systemd/pstore/` (`ccr` request line:
     UART2 TX 51 / RX 52). Not yet repeated with session 3's load (LE clicker + speaker + PC, after a wedge
     recovery). (b) ~~the rest of Stage 2~~ (done 2026-12-19: Task 5 ruled, Task 6 SCO answer and the
     upstream series; the whole-branch review is at the top of this item).
     Speaker tests: sink at 15 % (owner).
   - (Old, done) **hardware session 4** (owner present and listening; speaker + clicker + the PC). Before any
     test: arm `build/reference/wait-nolo.sh <image>` in the background (catches a panic reboot, keeps
     pstore), stream `dmesg -w` to the host, start btmon with `-p StandardOutput=null`.
     1. Repeat on v25-nodma: 2 min A2DP **judged by ear** (PIO at 3.69 Mbaud), OBEX 5 MB with the clicker.
     2. Crash hunt on v25 (DMA): re-create the crash run: clicker (LE) + speaker (ACL) + the PC connected
        (AVRCP/A2DP from the PC), A2DP played first, a wedge + recovery, then 5 MB pushes in a loop
        (`build/hw/bt-20261218-s3/h2p.sh TAG 5`). If it panics: read `/sys/fs/pstore/*` after the catcher
        reboots it. **Debug image ready** (built 2026-12-18 ~21:10, not booted, not committed):
        `build/zImage-n9-v25-dbg` = the v25 tree + `PANIC_ON_OOPS`, `SOFTLOCKUP_DETECTOR` (panic on),
        `DETECT_HUNG_TASK` (60 s, warn only), `WQ_WATCHDOG`, `DEBUG_LIST`, `SCHED_STACK_END_CHECK`; own
        release `7.4.0-rc7-n9-dbg+`, so its modules sit **beside** v25's in `/srv/n9-rootfs` (v25
        untouched; same `hci_nokia` srcversion B02E56DCE6BC439F1B340C8). Rebuild:
        `scripts/dev.sh sh build/build-dbg.sh` (tree `build/kernel-dbg`, modules `build/modules-dbg`).
        Read off the phone: the reset ~10 s after the last sign = `panic=10`, not the 30 s watchdog
        (`-T 30 -t 5`), and v25 has no `PANIC_ON_OOPS`, so the crash was most likely an oops in IRQ/softirq
        context (UART2 DMA, musb/NFS) or an explicit panic; nothing in 0031's code stood out. On plain
        v25, `sysctl kernel.panic_on_oops=1` gives the same oops-to-pstore path without the debug image.
     3. Then add 0031's "Tested on" paragraph (session 3 Step 2), and rule on the fe/pe row: a real line
        problem; look at the baud divisor and whether the errors line up with LE events in btmon.
   - Hardware session recipe (v25): boot `build/reference/wait-nolo.sh build/zImage-n9-v25`, then re-arm it in the background as a crash catcher; on the
     phone `systemd-run --unit=btmon-cap -p StandardOutput=null btmon -w ...` first (without the `-p` it floods the NFS journal and A2DP stutters); the fifo `bluetoothctl` agent and
     helpers in the session B entry; `pairable on` before pairing. If the chip wedges: check 0028
     (`modprobe -r hci_nokia` returns in seconds), `modprobe hci_uart; modprobe hci_nokia`, then add
     the "Tested on" line to 0028's commit. The live root already has the obexd drop-in.
   - Firmware and BD addresses never in the repo or this file: logs stay in `build/hw/bt-*/`.
2. Battery follow-ups, none blocking:
   - a charge to full (termination at 100 mA, ~1 h with the display off): **only when the owner
     asks**;
   - check the OCV capacity under charge (read 75 % at the start of v17 vs 55 % at the end of
     v16; Harmattan charge in between, or the estimate reads high with current flowing);
   - the unknown device at i2c-1 0x60 (answers, no DT node);
   - send 0012-0022 upstream (the owner adds `Signed-off-by`; 0018 touches the N900's isp1704,
     untested here).
3. Display extras, none blocking: TE (deferred by the owner), ULPS/low-power (with suspend),
   then send 0005-0011 upstream. `scripts/display-test.sh` still runs the full display checks.
4. The deferred 1 h Debian uptime test: **only when the owner asks**.
5. Optional: why reboot from 7.4 bypasses NOLO's USB mode.
6. ~~Rebase onto v7.4~~ (done 2026-12-23 as v43, not booted yet).
7. (Deferred with the Bluetooth series, see item 1.) Prepare 0001-0004 for upstream: the owner adds `Signed-off-by`, checks the N950 for
   0001/0002 (and whether it is HS and also wants the ROM RNG).

### Host

Arch Linux, kernel 7.3.9, 32 cores, 62 GB RAM, ~350 GB free on /home.

### Phone

Times below for 2026-12-22 and 23 come from the log files.

- 2026-12-24 ~11:00-11:20: v47-rescue, two unplugged runs, then v47 Debian (#57). Ended with `systemctl poweroff`, SIM in; no waiter.
- 2026-12-24 ~10:22-10:55: v46a Debian, one reboot, then v46a-rescue2: idle current with the SIM in and out (`build/hw/idle-20261224-*`, `power-20261224-10*`). Ended with `poweroff`, SIM out; no waiter.
- 2026-12-23 ~18:54-20:00: v45 then v45a Debian (#54), headphone plug detection (`build/hw/v45/`, `v45a/`, `jack-20261223-*`). Harmattan started once in between. Ended with `systemctl poweroff`; no waiter.
- 2026-12-23 ~16:59-17:09: v44 Debian (#53), light and proximity acceptance (`build/hw/v44/`, `als-20261223-17*`). Ended with `systemctl poweroff`; no waiter.
- 2026-12-23 ~16:26-16:45: v43 Debian (#52), regression and sensor ID (`build/hw/v43/`). Ended with `systemctl poweroff`; no waiter.
- 2026-12-23, after 11:08: no phone session. v42 built on the host. **State: powered off, no waiter.**
- 2026-12-23 ~10:56–11:08: v41e rescue, slow flash with no modules and through a staged driver load (`build/hw/blink-rescue/`).
- 2026-12-23 ~10:22–10:48: v41e Debian (#50), LED retest passed (`build/hw/led-v41e/`), after three transfers broken by the VirtualBox USB filter.
- 2026-12-22 ~18:11: stock Harmattan, vibrator check and refused attach (`build/hw/vibra-stock/`). The owner confirmed the shutdown.
- 2026-12-22 ~16:59–17:48: v41c Debian (#48) and rescue, then the v41d diagnostic (#49), blink tests (`build/hw/led-v41{c,d}/`). Powered off.
- 2026-12-22 ~12:27–13:03: v41, v41a and v41b LED sessions (`build/hw/led-20261222-*`, `led-v41a-*`, `led-v41b-*`). Powered off.
- 2026-12-21 ~21:53–22:05 (host time): v40 Debian RAM-booted over NOLO; touch, Wi-Fi and Bluetooth speaker
  handoff passed. `/run/n9-wifi.conf` removed, powered off with `systemctl poweroff`; the waiter was stopped first.
- 2026-12-21 ~21:36–21:50 (host time): v40 Debian RAM-booted, quiet tones on both outputs; four reboots, all caught by NOLO (forced reboot, sysrq `b` and `reboot` into v40-rescue, then `reboot` back into v40 Debian). Amplifier test, rescue loader and idle current passed. Touch and Wi-Fi were prepared but not started. Powered off with `systemctl poweroff`; no waiter.
- 2026-12-21 ~20:18–21:15 (host time): v38 Debian RAM-booted over NOLO. Task 6 Steps 3–7 passed: left/right correct, no loud pop, HP_VOL=21 approved at full scale (0 dBFS first off the ears, then on), `n9-dac33` UCM + PipeWire Speaker/Headphones with switching both ways (workaround for the armhf `wpctl set-default` bug), unbind/rebind independence. Battery check passed (charging, 1000 mA, 4.191 V, 100 %). Touch/Wi-Fi/Bluetooth regressions deferred by the owner. Logs `build/hw/audio-20261221-201824/`. Powered off with `systemctl poweroff`; no waiter.
- 2026-12-21 ~18:56–19:03: v38 booted over NOLO, both sound cards registered, headphone quiet-gain tests through step 21 passed. Owner requested stopping before channel and full-scale tests. Powered off with `systemctl poweroff`, no waiter.
- 2026-12-21 ~18:41–18:49: v37a and one reboot caught by NOLO. PipeWire speaker/microphone, both volume cap tests and interrupted playback passed. Amplifier low with both PCMs closed after reboot. Debian powered off with `systemctl poweroff`; no waiter.
- 2026-12-20 ~22:36–23:02 (host time): RAM-booted v37 once; hot-loaded the fixed `omap-twl4030` (0049). Raw audio tests passed, including repeated full-scale gain 63, 60 s music, clear mic and duplex at gain 6. Ended with `systemctl poweroff`; USB gadget disappeared. Corrected v37a modules and UCM/WirePlumber setup installed in the NFS root after shutdown. No waiter armed.
- 2026-12-20 ~16:35-16:55 (host time): v36-rescue (two runs), then `reboot -f` into the 6.18 reference (one run). Ended with `poweroff -f` from the reference.
- 2026-12-20 ~16:53-17:00 (host time): v36-rescue, two runs (`volt`, `cke`). Ended with `poweroff -f`.
- 2026-12-20 ~16:20-16:31 (host time): stock Harmattan, `stock-power.sh ret`, ~8 min unplugged.
- 2026-12-20 ~12:02-12:18 (host time): stock Harmattan, SDK mode, idle current log with 10 min unplugged. **Left running in
  Harmattan, cable in**; power it off before the next RAM boot. Files in its /dev/shm only (`n9-power.*`).
- 2026-12-20 ~11:10-11:25 (host time): v35-rescue, two boots (the first oopsed in a trace probe of ours and was reset with
  sysrq-b, caught by the waiter), three short runs with the cable out. Ended with `poweroff -f`.
- 2026-12-20 ~11:29-11:33 (host time): v36-rescue, one run with the cable out. Ended with `poweroff -f`.
- 2026-12-20 ~10:45-11:10 (host time): v35-rescue power log, ~19 min with the cable out, read-only survey. Ended with
  `poweroff`.
- 2026-12-20 ~10:32-10:50 (host time): v35-rescue retention test, then one unplanned Harmattan boot (the waiter watched the
  wrong port), then v35 Debian. Ended with `systemctl poweroff`.
- 2026-12-19 ~23:46-23:54 (host time): v34 stress, survey and one `systemctl reboot` caught by the armed
  waiter (v34 booted again). Ended with `systemctl poweroff`.
- 2026-12-19, after that (phone clock 22:14-22:20 UTC): power survey on v33 (`build/hw/pm-20261219-231544/`), `omap3_isp` unloaded
  for the last part, no catcher armed. Ended with `systemctl poweroff` (off the network in ~8 s).
- 2026-12-19 ~23:06-23:15 (host time): magnetometer session on v33 (`build/hw/mag-20261219-230733/`), no
  catcher armed. Ended with `systemctl poweroff` (off the network in ~9 s).
- 2026-12-19 ~22:54-23:00 (host time): keys session on v32 (`build/hw/keys-20261219-225541/`), no catcher
  armed. Ended with a press of the power key; off USB and the network.
- 2026-12-19 ~13:42-14:08 (host time): Wi-Fi session 3 on v30 (`build/hw/wifi-20261219-134323/`), ended
  with `systemctl poweroff` (off the network within 20 s); `/run/n9-wifi*.conf` deleted first; the
  catcher was stopped afterwards; no `psk=` in `build/hw/wifi-*`.
- 2026-12-19 ~12:00-12:14 (host time): two touchscreen sessions, v28 then v29 (`build/hw/touch-*`),
  each ended by the script's `systemctl poweroff`; the catcher was stopped afterwards.
- 2026-12-18 ~22:35-22:52 (host time): Stage 2 session 7 on v26-dbg (RX fix, regressions), one reboot
  after a Bluetooth KEY_POWER (fixed), battery 99-100 %. Ended with `systemctl poweroff`; the catcher
  was stopped first.
- 2026-12-18 ~22:14-22:35 (host time): Stage 2 session 6 on v25-dbg (RX trace), one crash caught and
  rebooted by the catcher, battery 99-100 %. Ended with `systemctl poweroff`; the catcher was stopped first.
- 2026-12-18 ~21:50-22:05 (host time): Stage 2 session 5 on v25-dbg (PM on vs auto), battery
  99-100 %. Ended with `systemctl poweroff`; the catcher was stopped first.
- 2026-12-18 ~21:13-21:41 (host time): Stage 2 session 4 on v25-nodma, then v25-dbg (reboot through the
  catcher), battery 99-100 %. Ended with `systemctl poweroff`; the catcher was stopped first.
- 2026-12-18 ~20:04-21:02 (host time): Stage 2 session 3 on v25 / v25-nodma (three boots: one crash
  reboot into Harmattan, one `systemctl reboot` caught by NOLO), battery 99-100 %. Ended with
  `systemctl poweroff` (off the network in ~9 s).
- 2026-12-18 ~18:03-19:21 (host time): Stage 2 session 2 on v24, battery 100 %. Ended with
  `systemctl poweroff` (off the network in ~18 s).
- 2026-12-18 ~17:21-17:50 (host time): Stage 2 session 1 on v22 (v23's `hci_nokia.ko` loaded
  mid-session), battery 100 %. Ended with `systemctl poweroff` (off the network in ~9 s).
- 2026-12-18 ~15:12-16:31 (host time): v21 session B (two boots), battery 100 %. Ended with
  `systemctl poweroff` (off the network in ~18 s). Bonded on the phone: the PC, Samsung keyboard,
  Keychron, ULT FIELD 3.
- 2026-12-18 ~14:27-14:45 (host time): v21 session A, battery 100 % at boot. Ended with
  `systemctl poweroff` (battery 100 %; off the bus within ~10 s), bonded with the host. Note:
  `systemctl stop bt-agent-yes` hangs (the `yes | bt-agent` pipe ignores SIGTERM): use
  `systemctl kill -s KILL bt-agent-yes`. The btmon capture stays in `/root/btmon-v21.snoop`.
- 2026-12-18 earlier: no phone session (v21 built off the phone). The phone is as the 2026-12-17
  session left it (Harmattan, on the charger).
- At the end of the 2026-12-17 Task 5 session A (v20, 23:12-23:42): `systemctl poweroff`
  (98 %, ~3.5 min because of the hung unload), then it powered up into Harmattan on the charger.
- At the end of the 2026-12-17 v20 RX-fix session (23:04-23:08): **powered off**
  (`systemctl poweroff`, ~4 min, battery 95 %).
- At the end of the 2026-12-17 Bluetooth bring-up session (v18 image + v19 modules, 22:44-22:58):
  **powered off** (`systemctl poweroff`, 14 min, battery 94 %).
- At the end of the 2026-12-17 Bluetooth baseline session (v17, 22:16-22:23): **powered off**
  (`systemctl poweroff`, ~7 min). The live NFS root now has BlueZ, PipeWire, user `n9` and the
  v18 modules.
- At the end of the 2026-12-17 v17 session (21:09:43): **powered off** (`systemctl poweroff`;
  about 8 min on v17, charged from 4.02 to 4.10 V on our kernel).
- Earlier sessions (2026-12-16 evening to 2026-12-17 v16): all ended powered off, a few minutes
  each; the one exception (17:38, stuck in `0421:0106` with a low battery) was recovered with a
  Harmattan charge.
- Charging: our kernel charges from USB since v17, so short sessions no longer drain the
  battery. NOLO still needs enough charge to come up: a flat battery keeps the boot ROM in
  `0421:0106`, so charge in Harmattan if it gets low.
- **OLED burn-in concern (owner, 2026-12-16):** mainline boots used to leave NOLO's disclaimer
  on the panel. Since v14 the built-in display replaces it ~4 s into every boot, and
  `consoleblank=60` turns the panel off when idle. Still power the phone off as soon as a check
  is done, and run long tests (the 1 h uptime test) only when the owner asks.
- Host state: `nfs-server` enabled, export `/srv/n9-rootfs` (Debian rootfs installed,
  root-owned, ~234 MB), NM dispatcher `/etc/NetworkManager/dispatcher.d/90-n9-docker-forward`.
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
   works on our kernel. The battery is not removable, so charge in Harmattan. *Charging works
   since v17 (2026-12-17), but the rule stands until the owner decides otherwise (open
   question 6); nothing is flashed without that decision.*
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
   0002 + LOCAL 0028).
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
   - prefer systemd's own watchdog handling (one device) plus a unit for the other, or keep busybox;
   - ~~display: `nokia,pyrenees` in panel-dsi-cm, DSS/DSI/panel DT, omapdrm and fbcon~~ (done
     for console use, v14; landscape console from v15); left: DRM rotation for a UI, TE, ULPS/low-power;
   - ~~touchscreen: `atmel,maxtouch` @ i2c2 0x4b~~ (done with factory settings, v29); **later: Nokia's
     ES40 settings into RAM only (design Approach 2), when a UI needs edge swipes**;
   - ~~keys~~ (done, v32, Next steps 0a);
   - ~~battery and charging: bq27521 gauge + bq24153 + a new TWL5031 BCC driver~~ (done, v17;
     `docs/superpowers/plans/2026-12-17-n9-battery-charging.md`);
   - Wi-Fi: wlcore SDIO on DT `&mmc3` (Harmattan's `mmc1`) with linux-firmware wl127x-fw-5
     + this phone's NVS from CAL (done 2026-12-19, v32, Next steps 1a);
   - ~~Bluetooth: hci_nokia~~ (Stages 1-2 done, v26; Stage 3 power with suspend);
   - ~~magnetometer~~ (done, v33, Next steps 0b); cpufreq (done, v34), cpuidle (C3 since v34, CORE/PER retention since v35; OFF mode open, Next steps 0);
   - start sending patches upstream.
2. **Phase 3:**
   - ~~audio (twl4030 codec, tlv320dac33, tpa6130a2; sound card in DT)~~ (done, v40; plug detection v45a);
   - Bluetooth SCO voice: **yes, it can go over HCI**. TI's vendor command
     `HCI_VS_Write_SCO_Configuration` (0xFE10) picks the SCO/eSCO path for later links: connection
     type 0 = codec (PCM pins), 1 = host (HCI). Its other fields set the TX packet length and the
     latency (TI SWRA751, CC256x VS HCI command guide, same command family as the WL127x). One TI
     E2E report says the wl1271 always sends 120-byte SCO packets whatever length is set ("wl127x
     sco mtu not observed"). The N9's firmware files (`ti1273.bin`, `ti1273_le.bin`, parsed
     2026-12-19) never send 0xFE10. Each sends one 0xFD06 (Write CODEC Config, the PCM pin
     setup), so the SCO path is the chip's default. The CC256x guide gives HCI as the default; on
     the WL1273 that's unchecked. Next check: an SCO link with btmon, to see whether SCO data
     shows up on HCI;
   - modem (nokia-modem/HSI + oFono): part 1 done 2026-12-24 (v46a, patched oFono: 2G, SMS, data, silent
     incoming calls); left: outgoing calls (not tried); call sound (part 2) done 2026-12-29 (v50);
   - ~~LP5521 LED~~ (done, v41e); SPI vibration (done, v42a);
   - ~~APDS-990x light/proximity~~ (done, v44, mainline `tsl2772`);
   - suspend/off mode (port the reference port's HS-3630 fixes);
   - pick a UI.
3. **Phase 4:**
   - camera;
   - accelerometer (lis3lv02d @3-1d), **on the owner's second N9**: this unit's sensor is broken;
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
6. Safety rule 2: charging works on our kernel now (v17). Keep RAM-boot-only with the stock
   kernel flashed, or start planning a flashed kernel (OneNAND `kernel` partition)? No rush:
   RAM boot works well for development.

## Unverified items to check as we go

- What caused the earlier USB SDK-mode unbinds. The link stayed up after reconnecting the phone.
- Whether p1 is completely empty. The surveyed samples were zero and the owner opted out of a full read. The complete p3 image was verified to be zero.
- Whether mainline `wlcore` works on the N9 with a CAL-derived NVS. The reference port used
  Nokia's old wl1271 driver. The CAL NVS itself is valid (912 bytes, CRCs pass; Next steps 1a);
  open: the chip's PG version (fuse MAC) and the idle current.
- flash-kernel's exact db fields for writing an MTD kernel partition with the DTB appended.
- The vibra and its amplifier: part numbers, a rated drive and rest time, real SPI rate and gaps, and the data line's level between transfers (v42, Task 6).
- The FM chip's driver status in mainline.
- `st_accel` failed with -121 on two v41e boots and `ak8975` with -110 on one of them (rescue, staged load); both not investigated.
- How SPI vibration behaves next to audio and Bluetooth (SDMA channels, CPU load): the reference port ran out of SDMA channels with all four McSPI enabled, as they are here.
- Whether NOLO R&D mode has side effects on the N9.
- ~~The L2 cache state after an unsigned RAM boot~~: on under 7.4 (latency measurement, 2026-12-16).
- Why `0xFFFF -b "<cmdline>"` breaks booting on NOLO 2.3.6, and why a reboot from 7.4 skips NOLO's USB stage.
- Whether ramoops survives a manual power cycle (it does survive a warm reboot).
- Whether dual-role MUSB works with a bare `-b` boot (never tested).
- 7.4 logs `onenand_wait: controller error = 0x0400` once at OneNAND probe (3.7 s). Probably a read-ECC
  report from the probe's reads, harmless with everything read-only, but check before ever writing OneNAND.
- The device at i2c-1 0x60 (next to the gauge and charger), no DT node.
- Whether the bq24155 has the LOW_CHG bit (0020 leaves it out to be safe).
- bq2415x on the N900 after 0018 (isp1704 now reports uA): untested, no N900 here.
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
