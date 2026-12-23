# N9 headphone plug detection

2026-12-23. Approach and behaviour approved by the owner in conversation. Nothing is built yet.

## Intent

Plug headphones in and the sound moves to them by itself, as on any phone (Claude's reading of the why; the owner did not
correct it).

## Behaviour

- **Plug in:** sound moves to the headphones within about a second, also mid-song, and also if they were in at boot.
- **Unplug:** sound returns to the speaker, and "Headphones" disappears from the outputs.
- **Bluetooth:** a connected speaker still wins over both. An output picked by hand still wins while it is available.
- **Volume:** the approved headphone limit (TPA6140A2 step 21) stays.
- **Video-out:** the jack's video switch (TVOUT_EN, GPIO 40) is held low, so the jack always carries audio.

## Not now

Headset microphone and buttons, telling plug types apart, TV-out.

## Constraints

- RAM boot only, nothing flashed; all safety rules of HANDOFF.md hold.
- Speaker, microphone, Bluetooth audio and headphone playback must keep working.
- Patches in mainline style, no AI co-author tags on kernel patches.
- Owner tests take about a minute.

## What is there (from the sources, not tested on our kernel)

- AvPlugDet is TWL GPIO 0, high when something is plugged in; the DT already enables its pull-up. It does not say what was plugged in.
- The headphone card (`sound/soc/ti/nokia-n9.c`, ALSA card `n9-dac33`) is separate from the speaker card and always offered today.
- PipeWire's ALSA plugin reads `JackControl` from UCM. WirePlumber 0.5.8 picks a card's "off" profile when no other is available.
- WirePlumber priorities today: speaker 900, headphones 800, Bluetooth higher than both.

## Approaches

- **A. Plug sensing only (chosen by the owner).** Any plug counts as headphones. Small: card driver, DT, UCM, priorities.
  Limit: a headset with the common CTIA wiring is treated as headphones and will probably sound thin, as the N9's jack is OMTP.
- **B. Recognise the plug type, as stock does (possible later, not yet).** Measures the microphone contact with the TWL5031's accessory
  block and MADC ADCIN10 to tell headphones, headsets, video cables and wrong pinouts apart. It is the base for headset
  microphones and buttons. More code, needs both sound cards, and the reference port (`dfl61.c`, `aci_detect()`) needed several
  fixes to get it right. It can be added on top of A.

## Design

- **Kernel:** the headphone card gets a jack fed by an optional GPIO from DT, reported to user space as a headphone jack control
  and input switch. The binding describes the property. The N9 DT adds the GPIO and holds TVOUT_EN low.
- **User space:** the headphone UCM profile names the jack control. The headphone priority goes above the speaker and stays
  below Bluetooth.

## How we know it works

1. The jack control follows the plug, also when the phone boots with the headphones in.
2. With music playing, plug and unplug move the sound both ways, and "Headphones" is listed only while plugged in.
3. A connected Bluetooth speaker keeps the sound when headphones are plugged in.
4. Speaker and headphone tones as before, no new kernel errors.

## Left to the builder

Patch split, names, debounce time, exact priority, kernel version number.
