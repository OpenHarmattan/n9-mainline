# N9 modem, part 2: call sound

2026-12-24. Approach and design approved by the owner in conversation. Items marked "my call" are Claude's. Nothing is built yet.

## Intent

A phone call on the N9 can be heard and spoken into, as part of getting the whole N9 working (Claude's reading of the why).
Part 1 left calls connecting in silence.

## Behaviour

- When a call connects, sound starts by itself, and it stops when the call ends.
- The other person is heard in the **earpiece**; the owner speaks into the built-in microphone.
- **Plugged-in headphones** take over from the earpiece, still with the phone's microphone.
- Outside calls nothing changes: the speaker stays the normal output, and the earpiece is not chosen for music.

## Not now

Loudspeaker calls (need echo removal, perhaps too heavy for this CPU), Bluetooth calls, headset microphone and buttons, a call
screen, starting the modem at boot, outgoing calls, upstream submission.

## Constraints

- All safety rules of HANDOFF.md hold: RAM boot only, eMMC and OneNAND read-only, the modem is never flashed.
- **The N9 dials nothing.** The SIM is prepaid; tests are calls from the owner's other phone to the N9.
- **Call sound is never saved.** Logs hold only levels, counts and timing. Phone numbers stay masked, as in part 1.
- **Quiet first:** the earpiece has never been used on our system. It starts low and is capped until the owner approves a level.
  First tones are played with the phone away from the ear.
- Patches in mainline style, no AI co-author tags on kernel patches. Owner tests take about a minute each.

## What is there (from the sources, not tested on our kernel)

- The modem and the SoC swap 20 ms PCM frames (8 or 16 kHz) over SSI channels 1 (control) and 2 (data), through
  `/dev/cmt_speech`. The driver, `CONFIG_CMT_SPEECH`, is built into v47.
- The reference port needed three fixes. Two are missing here: a control write waits for the previous one instead of failing
  with `-EBUSY`, and a flushed control channel is reported as `CS_ERR_PEER_RESET`. Its third, the pad states around SSI clock
  changes, must be compared with our parked pins (patches 0086-0088).
- Its tests without a SIM passed: control messages answered, 100 of 100 test frames intact. Speech frames in a call: never checked.
- Nokia's `libcmtspeechdata` (gitlab.com/libcmtspeechdata, last commit 2018-12-16) implements the modem's protocol and has an
  oFono example, `utils/cmtspeech_ofono_test.c`.
- The earpiece is on the TWL5031 card (DAC2, Earpiece Mixer), like the speaker. PipeWire does not offer it today.

## Approaches

- **A. A small service with libcmtspeechdata, oFono and PipeWire (chosen).** Least new code, keeps our sound setup. Risk: an old
  library that nobody is known to have used with a mainline kernel on the N9.
- **B. PulseAudio with `module-meego-cmtspeech`.** Written for this, but would replace PipeWire, which runs the speaker,
  headphones and Bluetooth.
- **C. Our own protocol code.** No old library, but repeats Nokia's work. Fallback if the library does not fit.

## Design

- **Kernel (next version after v47):** the two `cmt_speech` fixes as separate patches; the pad fix only if the comparison shows
  a need.
- **Library:** built from a pinned commit in the build container, like oFono, and installed in the NFS root.
- **Service:** follows oFono's calls on D-Bus, opens the speech link when a call becomes active, and connects it to PipeWire,
  which converts to 48 kHz. Short buffers; a missing frame becomes silence. On a modem reset it closes and reopens the link.
  Disabled at boot, like oFono (my call).
- **Earpiece:** a UCM device with a priority below the speaker, so only the service picks it.
- **Test tool:** a new mode of the existing modem test script, incoming calls only.

## How we know it works

1. Without a call: control messages answered and 100 of 100 test frames intact, no new kernel errors.
2. A tone in the earpiece, level approved by ear; the loudspeaker stays silent.
3. An incoming call: both sides hear each other for a minute, no growing delay, lost frames counted.
4. Headphones plugged and unplugged during a call move the sound and back.
5. Three calls in a row work; the link closes after each.
6. A call with USB unplugged, as the SSI clock may change then.
7. Afterwards speaker music, SMS and idle current with the modem off are as before.

Each step passes before the next one starts.

## Left to the builder

Service language, buffer sizes, names, resampling settings, microphone gain in calls, how much echo the earpiece causes.
