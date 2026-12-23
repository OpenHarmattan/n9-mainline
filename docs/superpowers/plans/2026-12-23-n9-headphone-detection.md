# N9 headphone plug detection implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [x]`) syntax for tracking.

**Goal:** Sound moves to wired headphones when they are plugged in and back to the speaker when they are pulled out.

**Architecture:** The headphone card (`nokia-n9.c`) gets an ALSA jack fed by the plug line, TWL GPIO 0. The UCM profile names that jack, so PipeWire offers "Headphones" only while something is plugged in, and WirePlumber's priority moves the sound. Shipped as v45.

**Tech Stack:** Linux v7.4 ASoC, OMAP3 device tree, ALSA UCM, PipeWire/WirePlumber 0.5.8, Debian 13 armhf.

**Spec:** [Approved design](../specs/2026-12-23-n9-headphone-detection-design.md)

## Global Constraints

- Safety rules in docs/HANDOFF.md: verified backups, RAM boot only, OneNAND and eMMC read-only, matching modules. No push, no upstream submission.
- Phone steps need the owner present. Logs go to `build/hw/`. End powered off with no boot waiter.
- Kernel branch `n9-v45` from `n9-v44~2`; the two LOCAL patches go back on last. No Signed-off-by from an AI and no AI co-author tag on kernel patches.
- Any plug counts as headphones. Headphone gain stays capped at TPA6140A2 step 21.
- First headphone playback of the session is quiet and off the ears.
- Owner tests take about a minute. Slow independent host checks run in parallel.

## Review Focus

1. Headphones already in at boot: selected without replugging (Task 3).
2. A slow or bouncing plug: the final state is right, no stuck state (Task 3).
3. Unplugging mid-song: playback carries on from the speaker, no stalled stream (Task 3).
4. A Bluetooth speaker connected while plugging in: it keeps the sound (Task 3).
5. Unbinding the sound card with the plug in: no crash, and the state is right after rebinding (Task 3).

### Task 1: kernel v45

**Files (kernel):** Modify `Documentation/devicetree/bindings/sound/nokia,n9-headphones.yaml`, `sound/soc/ti/nokia-n9.c`, `arch/arm/boot/dts/ti/omap/omap3-n9.dts`.
**Files (project):** Modify `kernel/n9.config`, `kernel/patches/`.

**Interfaces:** Produces the ALSA control `Headphone Jack` (boolean, card `n9-dac33`), an input device with `SW_HEADPHONE_INSERT`, and the debugfs jack injection files under `/sys/kernel/debug/sound/card*/Headphone_Jack/`.

- [x] **Patch 0080, binding:** optional `hp-det-gpios`, `maxItems: 1`, described as active when a plug is inserted. Extend the example. `dt_binding_check` passes, and an example with two GPIOs fails.
- [x] **Patch 0081, driver:** `struct snd_soc_jack jack` and `struct snd_soc_jack_gpio jack_gpio` in `struct n9_headphones`. At the end of `n9_dac33_init()`, and only if `hp-det-gpios` exists:
  - `snd_soc_card_jack_new(card, "Headphone Jack", SND_JACK_HEADPHONE, ...)`;
  - `snd_soc_jack_add_gpios()` with name `"hp-det"`, `gpiod_dev` = card device, `debounce_time` 200 ms. Return its errors, so probe deferral works.
  - New link `.exit` calls `snd_soc_jack_free_gpios()` if the GPIO was added. Otherwise devres frees the interrupt only after the card, and with it the jack, is gone.
  - **No DAPM pins on the jack.** The DAC33 supplies the bit clock, and from the source, cutting its path mid-song would power it down and stall the stream. Say so in a comment.
- [x] **Patch 0082, DT:** `hp-det-gpios = <&twl_gpio 0 GPIO_ACTIVE_HIGH>;` in `sound-dac33`. The pull-up is already set in `omap3-n950-n9.dtsi`.
- [x] **Patch 0083, DT:** hog GPIO 40 (`&gpio2` line 8) `output-low`, `line-name = "tvout_en"`, in the style of `cmt-en-hog`. Find the pad's address in the OMAP3630 manual or an existing board file (expected `OMAP3_CORE1_IOPAD(0x2086, ...)`, GPMC_A7, mode 4; not confirmed) and add its pinctrl entry.
- [x] Set `CONFIG_SND_JACK_INJECTION_DEBUG=y` in `kernel/n9.config`, with a comment: lets scripts simulate a plug.
- [x] Put LOCAL back on as 0084 and 0085, export the patches.
- [x] Checks, in parallel where independent: checkpatch (without sign-off), W=1 build of the driver, full replay against v7.4 with equal trees, DT diagnostics with none new against v44.
- [x] Build both images and modules. Save as `-v45` with hashes and logs in `build/feedback-v45/`. `build/modules-v44` must still match its recorded hashes. Commit the project branch.

### Task 2: user space and test script

**Files:** Modify `rootfs/overlay/usr/share/alsa/ucm2/conf.d/n9-dac33/HiFi.conf`, `rootfs/overlay/etc/wireplumber/wireplumber.conf.d/81-n9-audio.conf`. Create `scripts/jack-test.sh`.

**Interfaces:**
- Consumes: the control and debugfs files from Task 1.
- Produces: `scripts/jack-test.sh state|inject|plug [--keep]`, powering off at the end unless `--keep`, with the SSH, kernel check and logging pattern of `scripts/audio-test.sh`.

- [x] UCM: `JackControl "Headphone Jack"` in the `Headphones` device's `Value`.
- [x] WirePlumber: `n9-dac33` priority 800 -> 950, between the speaker (900) and Bluetooth (1010). Update the comment.
- [x] `state`: print the jack control, GPIO 0 and GPIO 40 levels, the PipeWire sinks and the default sink.
- [x] `inject`, no hands needed, with nothing plugged in. Through jack injection (`sw_inject_enable`, `jackin_inject`), fail unless each holds within 3 s:
  - out: no `n9-dac33` sink, default is the speaker;
  - in: the sink exists and is the default; out: gone again;
  - 10 fast toggles ending in "in", then "out": the right state each time;
  - injection is switched off again on every exit path.
- [x] `plug`, with the owner, about a minute: `state` first, then a quiet tone (`pw-play --volume 0.3`, 40 s) while the script asks for plug, unplug, plug, and records which sink the stream is on after each. Then one question: did the sound move each time, without a loud pop?
- [x] ShellCheck passes. Both SSH-side checks fail clearly when the control is missing (run against a stub `ssh`).
- [x] With the phone off: `scripts/build-rootfs.sh modules`, and copy the two changed overlay files into `/srv/n9-rootfs` as root-owned. Compare with the repository. Commit.

### Task 3: phone acceptance

Done 2026-12-23 on v45 (plug tests) and v45a (the rest), see HANDOFF. A double free at unbind was found and fixed here (v45a). `jack-test.sh` also got the modes `stress`, `rebind` and `bt`, and leaves the phone on instead of taking `--keep`.

**Files:** Modify `docs/HANDOFF.md`, this plan.

- [x] Backups verified. Boot v45 Debian with nothing plugged in. `uname -r`, eMMC read-only, failed units and dmesg compared with v44.
- [x] `state`: jack off, GPIO 40 low, speaker default, no saved `default.configured.audio.sink`. If "Headphones" is still listed, stop and debug before going on.
- [x] `inject` passes.
- [x] Owner: `plug`, then push the plug in slowly and pull it halfway out and back. The final state is right each time.
- [x] Unplug mid-tone: the tone continues from the speaker, no new xrun or DMA messages, and the headphone amplifier is off within seconds (register 0x01 of I2C 1-0060).
- [x] Bluetooth speaker connected at sink volume 15 %, then plug in: the sound stays on Bluetooth. Disconnect it: the sound goes to the headphones.
- [x] Unbind and rebind the headphone card with the plug in: no kernel complaint, the jack reads "in" again.
- [x] Reboot with the headphones in: they are the default without replugging.
- [x] Regression: `audio-test.sh quick` with the headphones out.
- [x] Record results, rollback steps to v44 (modules, image and the two overlay files) and option B as a possible later step in HANDOFF. Power off, no waiter. Commit.
