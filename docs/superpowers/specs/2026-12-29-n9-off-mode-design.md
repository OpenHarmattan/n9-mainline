# N9: OFF mode in idle

Draft, 2026-12-29. The owner picked approach A in chat; this document still needs their approval.

**Why.** Harmattan idles at 3 mA with OFF mode and at 8 mA held at retention (measured on this phone, 2026-12-20). Our kernel stops at retention: 16 mA with the DPLL3 stop of v47 on, 18.5 mA with it off (SIM in, modem off). OFF mode should save about 5 mA. The rest of the gap is a separate search.

**Goal.** The MPU, PER and CORE go OFF in idle on Linux 7.4, wake reliably, and nothing on the phone breaks. Off by default.

**Not goals.** Suspend (`mem`); L3 scaling while awake; SmartReflex; 1 GHz; any gain with USB plugged in (CORE stays on then, so Debian over NFS gains nothing); finding the rest of the idle current.

**It fails if** the phone can end up dead until a battery pull (the battery is not removable), or RAM is ever corrupted.

## Approaches

DPLL3 may not stay locked over CORE OFF (advisory 1.84), and may only stop with L3 at OPP50's rate and VDD2 at OPP100's voltage (1.85, workaround 2).

1. **A: extend our idle switch (picked).** L3 stays at OPP100 while awake. `dpll3-idle.c` lowers it right before the WFI, now for OFF too. Small, and normal use does not change. New: the reference port allows only retention when it lowers L3 this late.
2. **B: port the reference's L3 scaling (fallback).** L3 is usually at OPP50 before idle starts. Proven there, but large: display, USB, GPU and camera must hold the fast rate.
3. MPU OFF with CORE in retention only. Avoids the problem, and most of the gain. Rejected as the goal, but it is stage 3.

If A gives one wrong checksum or an unexplained reset in stage 4, stop and go to B. The other stages carry over.

## How A works

Read from our tree, not yet tried:

- After CORE OFF the ROM sets up DPLL3 and the SDRAM controller from the scratchpad, then jumps to our code in SDRAM. Mainline fills the scratchpad once, at boot, with the full rate.
- Entry: lower M2 and the refresh rate, then save the scratchpad, so that it describes the slow rate, then allow DPLL3 to stop.
- Exit: the SRAM is empty after CORE OFF, and the routine that changes M2 runs from there. So restore the SRAM first, then lock DPLL3, then raise M2 and the refresh rate. Until then the phone runs at the slow rate, which is safe.
- The saved CM registers must not bring back a wrong DPLL3 mode or M2 in between.
- If CORE did not really go OFF, the existing retention exit applies.
- All conditions of v47 stay. If one fails, CORE does not go OFF in that idle.

## Stages

Each is its own set of patches and its own kernel version, tested before the next. Code from the reference port or Nokia is credited in the patch.

1. **Safe reboot.** N9 only: the global software reset, as Nokia. Mainline's DPLL3 reset runs the TWL's sleep script, which left the reference phone dead. Also note whether NOLO's USB mode now comes up after `reboot`, an open item.
2. **Groundwork, OFF still impossible to enter.**
   - Secure RAM: 0xC040 bytes in a reserved area at 0x8f100000 (the ROM needs it below 0x90000000), saved before every CORE OFF. A negative result means retention this time; a positive one counts as saved. Not `no-map`: the reference did not boot with that.
   - SDRC_POWER put back after OFF on the 3630 too.
   - L2 auxiliary control through the PPA, and erratum 1.107 at boot.
   - The scratchpad saved again after DPLL1 changes.
   - GPIO outputs held by their pulls over PER OFF (erratum 1.45).
   - I/O wake-up chain, and wake-up bits on the pads of the GPIO interrupts in use.
3. **MPU OFF,** CORE at retention, on the test switch below.
4. **CORE and PER OFF with approach A,** still with the plain `ti,twl4030-power`. This tests the wake-up without the TWL cutting voltages.
5. **Drivers that lose their state:** I2C (the reference found a 10 ms wait after each OFF), the SSI port's stale status, mailbox, UART2 and Bluetooth, audio, display, Wi-Fi.
6. **Nokia's TWL scripts and resource settings.** Only with stage 1 in the same kernel. Then the regulator driver must not rewrite the sleep settings.
7. **Tuning:** oscillator start-up 3.45 ms instead of 10, Nokia's idle state latencies, Nokia's rule for when OFF is worth it.

## Switch

OFF is entered only with `pm_debug/enable_off_mode` at 1, which stays 0 at boot. Nothing sets it by itself, also not a new `twl_power` compatible. Until stage 4 the kernel turns a request for CORE or PER OFF into retention.

## Tests

- RAM boot only. Rescue image, eMMC unbound, cable out, results logged to RAM, `wait-nolo.sh` running on the PC.
- Every OFF test has 4 MB checksums, counts of OFF entries, refusals and failed secure saves, and the kernel log.
- A new mode in `scripts/power-log.sh` compares retention and OFF in one boot. That script and the docs now say never to write `enable_off_mode`; this changes only for kernels from stage 3 on.
- Runs longer than about 5 minutes need the owner's OK each time.
- After stage 1: 10 reboots, each back in NOLO or Harmattan without help.
- Before stage 6: the owner's explicit OK, with the battery well charged.

## Accepted when

- At least 1,000 CORE OFF entries with checksums, none wrong, no failed secure save left unhandled, no kernel errors.
- At least 3 mA less than retention with the DPLL3 stop, in the same boot. Less than that: ask the owner whether to keep it.
- Wake-up works by power key, volume keys, RTC alarm, USB plug and touch once the screen is on.
- After OFF: SDRAM speed as before, and Wi-Fi, Bluetooth, sound, modem link, display and touch work. What needs Debian with OFF active cannot be tested over NFS, so it is loaded in the rescue system or written down as untested.
- With the switch off, nothing changes against v50.

## Left to the builder

Patch split, names, and whether the scratchpad is rebuilt on every entry or its few changed words are written directly.
