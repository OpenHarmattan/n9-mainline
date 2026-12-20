# N9 audio: speaker, microphones, headphones

2026-12-20. Scope agreed in conversation with the owner; the approach and the items marked "my call" are Claude's. Nothing is built yet.

## Intent

Debian on the N9 plays and records through the phone's own hardware, so it can be used without a Bluetooth speaker
(my reading of the why; the owner did not correct it).

## Goals

1. **Loudspeaker and built-in microphones.** PipeWire shows one output and one input. The speaker amplifier is on only
   while something plays.
2. **Wired headphones** as a second output, chosen by hand.

**Later, wanted by the owner, after other work:** plug detection, i.e. automatic switching between speaker and headphones.
The N9's jack also has to tell headsets and video cables apart, so it gets its own design.

**Not now:** headset microphone and buttons, FM radio, TV-out, call audio (needs the modem), Bluetooth voice, the DAC33's
low-power FIFO mode. The earpiece is wired in the card but not offered by PipeWire (my call).

## Constraints

- **Quiet first.** The first playbacks run at low volume, and the maximum is capped until the owner has listened to it.
- RAM boot only; nothing is flashed. All safety rules of HANDOFF.md hold.
- Must keep working: charging, touch, Wi-Fi, Bluetooth A2DP, CORE retention when nothing plays.
- Patches in mainline style, so they can be sent upstream later. No AI co-author tags on kernel patches.

## What is there (read in the sources, not tested on our kernel)

- Speaker, earpiece and microphones: the TWL5031's codec (mainline `twl4030`) on McBSP3, I2S, codec as clock master. The
  speaker is on PREDRIVER, its amplifier's enable on TWL GPIO 7, which floats today. The digital microphone is DIGIMIC0 with Mic Bias 1.
- Headphones: TLV320DAC33 on McBSP2 (left justified, codec master, 32768 Hz sleep clock), reset GPIO 60, interrupt GPIO 53, AVDD from
  VAUX4; then a TPA6140A2 amplifier at I2C 0x60.
- The codec drivers, the McBSP driver and the `omap-twl4030` card driver are in our config as modules.
- PipeWire and WirePlumber run on the phone as user `n9`.

## Approaches

- **A. Mainline's card drivers plus small additions (chosen, my call).** `ti,omap-twl4030` for card 1: it takes the McBSP and the routing
  from DT, but has no amplifier switch, so it gets a few lines for optional auxiliary devices and the amplifier becomes a `simple-audio-amplifier`.
  Card 2 is a generic DT card if its clock set-up allows, else a small machine driver. Least code, easiest to upstream.
- **B. Port the reference's `dfl61.c` (1366 lines).** Known to work on this phone, but it exists to satisfy Harmattan: names, sysfs paths, ECI,
  jack classification. Most of it would be dead weight here. Used as the wiring reference and credited.
- **C. One new N9 machine driver for both cards.** Clean, but new code where mainline already has most of it. Fallback if A hits a wall.

## Design

- **Kernel 1 (speaker, microphones):** DT nodes for the TWL audio block, McBSP3, the card and the amplifier; the `omap-twl4030` addition with its
  binding. The amplifier's pin is driven low from probe on.
- **Kernel 2 (headphones):** DT nodes for McBSP2, DAC33 and TPA6140A2; the second card. To settle while planning: how the DAC33 gets its sleep clock
  in DT, and whether mainline treats the TPA6140A2 as its own model (the reference had to fix that).
- **Userspace:** ALSA UCM profiles in `rootfs/overlay`, so PipeWire offers "Speaker", "Microphone" and "Headphones" with sane mixer settings,
  and the volume cap.

## How we know it works

1. `aplay -l` lists the card; a quiet tone from the speaker, confirmed by the owner's ears; then music for 1 min without dropouts in the log.
2. A recording from the built-in microphone, copied to the PC and recognisable.
3. The amplifier's pin reads high while playing and low within seconds of stopping.
4. Headphones: left and right the right way round, no loud pop.
5. The idle current repeated on the rescue image (about one minute). It was 35-36 mA; it must not go up.
6. Charging, touch and Bluetooth A2DP still work.

## Left to the builder

Patch split, exact mixer values, UCM layout, the kernel version numbers.
