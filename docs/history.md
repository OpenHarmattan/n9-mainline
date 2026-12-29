# History

Moved from `docs/HANDOFF.md` on 2026-12-29, wording unchanged. The old status log, newest first, the phone sessions and the first milestone's plan. Kept as a record, not as the current state: see [HANDOFF.md](HANDOFF.md).

## Status log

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

## Goal at the start

Nokia N9 (RM-696, TI OMAP3630 HS, 1 GB RAM, stock MeeGo Harmattan PR1.3 on 2.6.32):

1. An **upstream-first mainline Linux kernel**. Updating to a new release should mean rebasing a
   small patch stack, and ideally nothing once the work is upstream.
2. A **fully working plain Debian 13 "trixie" armhf** system on it: Debian toolchain, stock trixie
   repos, apt upgrades.

**Milestone 1:** a bare system boots on the new kernel.

## Summary as of 2026-12-23 (v45a)

**At a glance (2026-12-23).** Baseline: **v45a** = image `build/zImage-n9-v45{,-rescue}` + modules `build/modules-v45a`
(already in the NFS root), mainline v7.4 + 85 patches, kernel branch `n9-v45`, everything merged into `main` (local, not
pushed). Working: display, touch, keys, charging, Wi-Fi, Bluetooth, speaker, microphones, headphones with plug detection,
notification LED, vibration, magnetometer, light and proximity sensor. A Bluetooth speaker takes over and
hands back. **Bluetooth Stage 2 is done** (summary below); its upstream series waits in
`kernel/upstream/` for the owner's `Signed-off-by`. Open from Bluetooth: the OBEX-push kernel crash
(2 in ~39 on v25, 0 in 60 on v26). Debian 13 armhf on an NFS root over USB ECM
(`root@192.168.2.15`).

## PC used until the reinstall

Arch Linux, kernel 7.3.9, 32 cores, 62 GB RAM, ~350 GB free on /home.

## Phone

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

## First milestone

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

## Phase outline as of 2026-12-29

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

## Questions to the owner as of 2026-12-29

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
