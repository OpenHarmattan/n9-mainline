# N9 notification LED and vibration

Start from v40 on main. Give plain Debian on RM-696 a controllable white notification LED and timed vibration. Land and verify the LED independently before enabling the vibrator. Keep the stock kernel flashed, RAM-boot with the existing Debian NFS root and matching modules, and keep phone storage read-only. Follow docs/HANDOFF.md for backups, boot and shutdown. No notification daemon, UI policy, Harmattan ABI, firmware distribution or upstream submission in this work.

## Approaches

Use the mainline LP5521 driver and LED class. Direct brightness and the timer trigger cover basic notifications. Also exercise the LP5521 engine for a breathing pattern so the CPU needn't schedule every brightness step. Keep pattern selection in userspace.

The owner chose a new SPI input driver with FF_RUMBLE. Nokia's custom periodic effects would reuse its playback code but require a userspace waveform producer such as Harmattan's immvibed. Standard rumble moves that responsibility into the driver and supports existing Debian evdev clients. GPIO alone controls amplifier power and cannot supply the waveform.

## LED

Use external/linux_mainline_rm696/arch/arm/boot/dts/ti/omap/omap3-n9-nokia.dtsi and external/rm696_mainline_port/NOTES.md as board evidence. Describe I2C2 address 0x32, active-high GPIO 41, external 32 kHz clock, charge pump off and only channel 0, white, function status. Use 5 mA nominal and stay at or below 5 mA in testing. Check binding units and current limits against the target tree.

The target LP55xx parser accepts explicit charge pump off, but leds-lp5521.c defines R_TO_BATT without setting it. Set that bit for the verified off configuration after checking other users. Compare the reference CONFIG 0x64 with the target driver's settings. Isolate any necessary driver or binding changes from the board patch and preserve defaults for other boards. Verify engine stop returns channel 0 to direct control. Fix in the driver if reproduced, without interrupting unrelated active channels.

Record the initial glow, test off, dim, brighter, timer blink, off, engine breathing, stop, direct brightness again and off. Have the owner confirm each visible change. Compare against the starting glow since the reference saw residual light even with GPIO 41 low. Check logs and repeat after reload.

## Vibrator

Before powering the amplifier, establish a known working waveform from local Nokia sources or an observed short stock effect on the owner's phone. If sources are insufficient, arrange a stock Harmattan session with the owner and observe a test client’s FF_CUSTOM upload at the evdev ioctl boundary, including the sample data. A pulse felt by hand alone is insufficient. Record rate, bit order, idle level, repetition, amplitude encoding and duration. Use the reference drivers/input/misc/vibra-spi.c as transport evidence only. It sends 32-bit words at up to 750 kHz on McSPI2 SIMO with GPIO 182 high and 1 ms startup. Check actual controller rate, pad ownership and SPI conflicts on our tree. Leave clock and chip-select pads in their existing roles. If waveform evidence is unavailable, stop before energized tests and report what is missing. Never guess a drive pattern or ship proprietary buffers.

Add a binding, driver and RM-696 DT node in separate patches. Use input_ff_create_memless and a sleepable worker. Combine strong and weak magnitudes by maximum. Start with one validated intensity for any nonzero request, scaling only if supported by evidence. Generate the signal independently from measured parameters. Zero stops. Enforce a driver-side deadline no longer than the verified pulse, independent of updates and overlapping requests. Require a zero transition and a verified minimum rest interval before rearming. Establish that interval from a stock repeating sequence or hardware documentation. Until then allow just one isolated test pulse per probe and defer general use. Use bounded transfers, check the latest requested state between transfers and silence stale work on cancellation. Keep power low at probe and drop it promptly on stop, error, close, suspend, unbind and shutdown. Prevent reactivation during teardown. Resume idle.

Test waveform packing and timing against known vectors off phone, including zero and maximum magnitude. Test stop, replacement and failed transfer cleanup. First verify with power disabled where feasible. Then use a timed evdev test with the owner present, starting with a single short pulse within the known stock envelope. Confirm by feel, repeat with early stop and close, verify GPIO low and check logs. Stop testing on unexpected sound, sustained drive or errors.

## Verification and delivery

Use the existing numbered kernel patch stack, config fragment, binding checks, DT diagnostic comparison and Debian/rescue builds for each stage. Keep the last passing image and modules available. Add repeatable host-run tests with cleanup on interruption and logs under build/hw. Repeat LED control after vibration and check for audio or SPI conflicts. Record results, limitations and rollback in HANDOFF. Leave the phone powered off and no boot waiter running. The builder chooses test tooling, patch numbering and implementation details within these limits.
