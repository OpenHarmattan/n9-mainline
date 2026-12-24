# N9 Call Sound Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** An incoming call on the N9 is heard in the earpiece (or plugged-in headphones) and the caller hears the N9's microphone.

**Architecture:** A root Python service, `n9-callaudio`, watches oFono, selects the output and starts a small C program, `n9-callpipe`, for the length of a call. `n9-callpipe` runs as user `n9` and moves frames between Nokia's `libcmtspeechdata` and two PipeWire streams. Two processes, because oFono's D-Bus rules admit only root and PipeWire runs as `n9`.

**Tech Stack:** Linux 7.4 (C), libcmtspeechdata 2.1.1, PipeWire 1.4.2, WirePlumber 0.5.8, oFono 2.16 (patched), Python 3.13 with python3-dbus and python3-gi, ALSA UCM.

**Spec:** `docs/superpowers/specs/2026-12-24-n9-call-sound-design.md`

## Global Constraints

- RAM boot only; eMMC and OneNAND read-only; never flash the modem; `CONFIG_HSI_CHAR` stays off (`docs/HANDOFF.md`, "Safety rules").
- The N9 dials nothing and sends nothing. Tests are calls from the owner's other phone.
- Call sound is never written to a file. Logs hold only counts, levels and timing; phone numbers are masked.
- **If the earpiece cannot be selected, there is no sound. Never fall back to the loudspeaker.**
- Earpiece starts quiet: `DAC2 Digital Fine Playback Volume` 33, `Earpiece Playback Volume` 1. Raised only with the owner's approval.
- Disabled at boot, like oFono. Kernel patches: mainline style, no AI co-author tags. LOCAL patches stay last.
- Radio tests at 50 % battery or more. Owner tests about a minute each. Nothing is pushed.
- Branches: project `n9-callsound`, kernel `n9-v48` from `n9-v47`. Keep v47 images and modules for rollback.

## Review Focus

1. The headphones are pulled out mid-call: sound must land in the earpiece, not the loudspeaker (Task 4 test `test_route_is_earpiece_even_with_headphones`, Task 6 Step 4).
2. The modem or oFono dies mid-call: the pipe stops and the speaker route comes back (Task 4 test `test_ofono_vanishing_stops_everything`).
3. A second call waits, or the call is on hold: sound must not stop or start twice (Task 4 test `test_waiting_and_held_calls`).
4. Modem and sound card clocks drift: delay must not grow (Task 3 test `overflow_drops_oldest`).
5. The modem changes between 8 and 16 kHz during a call: pitch must stay right (Task 3 test `rate_change_empties`).

---

### Task 1: Kernel v48

**Files:**
- Modify: `external/linux/drivers/hsi/clients/cmt_speech.c`, `external/linux/arch/arm/boot/dts/ti/omap/omap3-n9.dts`
- Create: patches re-exported to `kernel/patches/` (three new, before the LOCAL ones)

**Interfaces:**
- Produces: `build/zImage-n9-v48`, `build/zImage-n9-v48-rescue`, `build/modules-v48`; `/dev/cmt_speech` that waits instead of returning `EBUSY` and reports `CS_ERROR | CS_ERR_PEER_RESET`.

- [ ] **Step 1:** Create kernel branch `n9-v48`. Port from `external/linux_mainline_rm696`, crediting its author, one patch each:
  1. `HSI: cmt_speech: Wait for a pending control write` (reference 4fba8507b): in `cs_hsi_command()`, before `local_bh_disable()`, wait on `hi->datawait` up to `CS_HSI_TRANSFER_TIMEOUT_MS`; wake it in `cs_hsi_write_on_control_complete()`. Also wake it in the write error path, which the reference does not.
  2. `HSI: cmt_speech: Report a flushed control channel as a peer reset` (6a7b35f30): in `cs_cmd_destructor()`, notify after dropping `hi->lock`.
  3. `ARM: dts: ti: omap3-n9: Hold the modem link still around SSI clock changes` (cf6e32591). Our idle state is the one it fixes: it floats the data and flag pads and leaves GPIO 154 undriven. Our `ssi_pins_sleep` (modem off) stays as it is.
- [ ] **Step 2:** Re-export the patches; `scripts/dev.sh scripts/build-kernel.sh`. Expected: config check passes, no new warnings in the changed files, `checkpatch --strict` clean, DT check no worse than `build/dtcheck-n9.txt`. Replay all patches on `kernel/BASE`: the tree equals `n9-v48`.
- [ ] **Step 3:** Copy the outputs to the v48 names above. Commit `kernel v48: speech link fixes for calls`.

### Task 2: Library and link test

**Files:**
- Create: `scripts/build-callaudio.sh`, `rootfs/callaudio/cmtspeech-0001-kernel-timestamp.patch`, `rootfs/callaudio/callpipe.c`, `rootfs/overlay/etc/udev/rules.d/73-n9-cmt-speech.rules`
- Modify: `scripts/build-rootfs.sh` (step `callaudio`, modelled on `ofono`, also run by `install`)

**Interfaces:**
- Produces: `/usr/local/libexec/n9-callpipe`; `n9-callpipe --ramp N` exits 0 when N of N test frames return intact, else 1, and prints `ramp: OK/N`.

- [ ] **Step 1:** Write `scripts/build-callaudio.sh` on the pattern of `scripts/build-ofono.sh` -> `build/callaudio/n9-callpipe` (armhf). It clones `https://gitlab.com/libcmtspeechdata/libcmtspeechdata.git`, checks out `fcc1df71ff3747c34b0a00d6a552b334dfd41906` and stops if that is not `HEAD`. Compile `cmtspeech_nokiamodem.c cmtspeech_msgs.c cmtspeech_backend_common.c sal_debug.c` in directly, with `HAVE_LINUX_CS_PROTOCOL_H=1` and the kernel's own header. TLS checking stays on.
- [ ] **Step 2:** The patch: the library copies `sizeof(struct timespec)` from the shared page, but the kernel writes two `__u32` (`struct cs_timestamp`), and Debian's armhf uses 64-bit time. Read `struct cs_timestamp` and convert the fields.
- [ ] **Step 3:** `callpipe.c` with `--ramp N` only: `cmtspeech_test_data_ramp_req(ctx, start, 81)` every 20 ms, never back to back (that resets the modem), checking each 324-byte frame.
- [ ] **Step 4:** udev rule: `KERNEL=="cmt_speech", GROUP="audio", MODE="0660"` (`n9` is in `audio`).
- [ ] **Step 5:** Run the build. Expected: `file` says ARM EABI5 hard-float, no warnings from `callpipe.c`. Commit.

### Task 3: Frame buffering and the PipeWire side

**Files:**
- Create: `rootfs/callaudio/framebuf.h`, `rootfs/callaudio/framebuf.c`, `scripts/callaudio-host/test_framebuf.c`, `scripts/callaudio-host/Makefile`
- Modify: `rootfs/callaudio/callpipe.c`, `scripts/build-callaudio.sh`

**Interfaces:**
- Produces, mono S16LE, not thread safe (everything runs in one `pw_main_loop`):

```c
#define FB_MAX_FRAMES 5     /* 100 ms: more than this is dropped */
#define FB_START_FRAMES 2   /* 40 ms gathered before the first read, and again after running dry */
struct framebuf;            /* counts: dropped_frames, silent_frames, peak */
void fb_reset(struct framebuf *fb, unsigned int rate);       /* 8000 or 16000: frame = rate / 50 samples */
void fb_write(struct framebuf *fb, const int16_t *s, size_t n);
size_t fb_read(struct framebuf *fb, int16_t *s, size_t n);   /* always fills n, silence if short; returns real samples */
```
- Produces: `n9-callpipe --sink NODE_NAME --source NODE_NAME`. Runs until SIGTERM, then ends the speech link and exits 0; exits 3 on a modem reset it cannot recover from within 5 s. Every 5 s one JSON line on stderr: `state, rate, dl, ul, dl_dropped, dl_silent, ul_dropped, ul_silent, dl_peak_db, ul_peak_db, fill_ms`.

- [ ] **Step 1:** Write the failing host tests: `starts_after_two_frames`, `short_read_is_silence_not_garbage`, `overflow_drops_oldest` (write 1000 frames, read 990: fill never above 5 frames, newest samples kept), `runs_dry_then_gathers_again`, `rate_change_empties` (`fb_reset` to 16000: fill 0, frame 320), `peak_of_silence`.
- [ ] **Step 2:** `make -C scripts/callaudio-host test` fails to link; implement `framebuf.c`; all pass, also with `-fsanitize=address,undefined`.
- [ ] **Step 3:** Pipe mode in `callpipe.c`:
  - `cmtspeech_descriptor()` watched with `pw_loop_add_io`; `cmtspeech_state_change_call_status(true)` at start, `false` at SIGTERM, then up to 1 s for the link to close.
  - Follow the transitions in `utils/cmtspeech_ofono_test.c`. Create the streams at `TR_3_DL_START`, recreate them if the rate changes. Use the rate of `speech_config_req`.
  - Each downlink frame goes into the playback buffer. In `ACTIVE_DLUL` it also triggers one uplink frame from the microphone buffer: both directions then run on the modem's clock. Modem timing messages are counted, not followed.
  - `CMTSPEECH_EVENT_RESET` or an error: close, reopen, start again.
  - Streams: mono S16 at the call's rate, `media.role=Communication`, `node.latency` 20 ms, `target.object` from the options.
- [ ] **Step 4:** Build for armhf, commit.

### Task 4: Earpiece and the call service

**Files:**
- Modify: `rootfs/overlay/usr/share/alsa/ucm2/conf.d/n9-twl5031/HiFi.conf`, `scripts/build-rootfs.sh`
- Create: `rootfs/callaudio/callaudio.py` (installed as `/usr/local/sbin/n9-callaudio`), `rootfs/callaudio/n9-callaudio.service`, `scripts/test_callaudio.py`

**Interfaces:**
- Consumes: `n9-callpipe` options and exit codes from Task 3.
- Produces: UCM device `Earpiece`; class `CallAudio(audio, log)` with `calls_changed(states: dict[str, str])`, `ofono_gone()`, `tick()`; `audio` has `set_route(name) -> bool`, `route() -> str`, `headphones() -> bool`, `start(sink)`, `stop()`, `running() -> bool`.

- [ ] **Step 1:** UCM: `SectionDevice."Earpiece"`, same PCM, `PlaybackPriority 100` (speaker 200), each device listing the other under `ConflictingDevice`. Enable: coarse 0, fine 33, DAC2 analog 12 and on, `Earpiece Playback Volume` 1, `Earpiece Mixer AudioL2` on. Disable: that switch off.
- [ ] **Step 2:** Write failing tests with a fake `audio`:
  - `test_starts_on_active_not_on_ringing`: `incoming` starts nothing, `active` does; the route is set before `start`.
  - `test_no_route_no_sound`: `set_route` returns False, or `route()` still says `Speaker`: `start` is never called.
  - `test_route_is_earpiece_even_with_headphones`: `start("headphones")`, and the built-in card is on `Earpiece` all the same.
  - `test_plug_and_unplug`: `tick()` moves the sound once per change.
  - `test_waiting_and_held_calls`: `active`+`waiting`, then `held`: one `start`, no `stop`.
  - `test_ends`: no call left: `stop`, then route `Speaker`.
  - `test_ofono_vanishing_stops_everything`; `test_pipe_dies`: restarted at most 3 times a call.
  - `test_route_stolen`: `route()` changes to `Speaker` during a call: `stop` first, then set again and start.
- [ ] **Step 3:** Implement. Sound runs while any call is `active` or `held`. `tick()` once a second, only during a call. Only modems whose path starts with `/n900_` count (Bluetooth phones appear in oFono too). The real `audio` runs `pw-dump`, `pw-cli set-param <device> Route` (`save: false`) and `n9-callpipe` as `n9`, the way `scripts/jack_test.py` does. The log never contains call properties other than the state.
- [ ] **Step 4:** Unit: `PartOf=ofono.service`, `After=ofono.service`, `WantedBy=ofono.service`, and `ExecStopPost` that sets the route back to `Speaker`. The `callaudio` install step enables it: it starts with oFono, which is off at boot.
- [ ] **Step 5:** `python3 -I scripts/test_callaudio.py` passes. Commit.

### Task 5: Phone, without a call

**Files:**
- Modify: `scripts/modem-test.sh`, `scripts/modem_test.py`, `scripts/test_modem_test.py`, `scripts/audio-test.sh`

**Interfaces:**
- Produces: `modem-test.sh link` (no SIM needed), `modem-test.sh call-sound` (Task 6), `audio-test.sh earpiece`.

- [ ] **Step 1:** Host tests first, then the modes. `link`: modem on, `--ramp 100`, modem off. `call-sound`: register, wait 90 s for an incoming call, answer, hold 60 s, hang up; passes when `n9-callpipe` exited 0, `dl` and `ul` grew by 45 to 55 frames a second, and `fill_ms` stayed at 100 or less. It has no `--outgoing`: test that it is refused. `earpiece`: tones at fine 33, then steps of 6 up to 63, one question each, stopping at the owner's first "too loud".
- [ ] **Step 2:** Install modules and user space in the NFS root, boot v48. Expected: no new kernel errors, modem off after start, eMMC read-only.
- [ ] **Step 3:** `modem-test.sh link` three times. Expected: `ramp: 100/100`, no "Write still pending", "Cmd flushed" or "SSI error" beyond the one known at first power-up. **Stop point:** if frames do not come back, find out why before going on.
- [ ] **Step 4:** Check that PipeWire lists both routes, that Speaker is the default, and that with `Earpiece` set the amplifier's GPIO stays low while a tone plays.
- [ ] **Step 5 (owner, 1 min):** `audio-test.sh earpiece`, phone away from the ear for the first tone. Put the approved level into the UCM file. Commit.

### Task 6: Calls (owner, other phone)

- [ ] **Step 1:** `modem-test.sh call-sound`: both sides count aloud to ten. Record: heard both ways, echo on the other side, delay, frame counts, CPU load. **Stop point:** if there is silence, use the library's `CMTSPEECHDEBUG=io,trace` (messages only, no sound data) and fix that first.
- [ ] **Step 2:** If the owner's voice is too quiet or clips by `ul_peak_db`, change the gain in the pipe, not the shared microphone setting.
- [ ] **Step 3:** Three calls in a row; `/dev/cmt_speech` closed after each (`fuser`).
- [ ] **Step 4:** A call with headphones plugged in, pulled out and plugged in again. The loudspeaker must stay silent throughout.
- [ ] **Step 5:** A call with USB unplugged. **The root file system is on NFS over USB**, so this cannot run as is: load everything needed into memory first or use Wi-Fi for NFS; if neither works within an hour, record it as not tested and ask the owner.
- [ ] **Step 6:** Hang up from the other phone, and once from the N9. The speaker route returns both times.

### Task 7: Finish

- [ ] **Step 1:** Regressions: `audio-test.sh quick`, one incoming SMS, `jack-test.sh`, a short Bluetooth tone, and unplugged idle current with the modem off (SIM in: 18.5-18.8 mA on v47 with DPLL3 stop off).
- [ ] **Step 2:** Update `docs/HANDOFF.md`: results, limits, the way back to v47, what was not tested. Commit.
- [ ] **Step 3:** Merge into `main` only after the owner's OK. Nothing is pushed.
