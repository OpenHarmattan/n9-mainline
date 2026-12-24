# N9: let DPLL3 stop in CORE retention (kernel v47)

Approved by the owner in chat, 2026-12-24.

**Why.** Patch 0043 keeps DPLL3 locked for good (TI SPRZ319F advisory 1.85, workaround 1). That cost about 4.5 mA of idle current when measured on v36 (34.7-35.0 against 30.5 mA, no SIM). With the SIM in and the modem off the phone now idles at 19 mA; stock held at retention draws 8.

**Goal.** Workaround 2: DPLL3 may stop during CORE retention, with L3 at OPP50's rate (97.6 MHz SDRC) and VDD2 at OPP100's voltage (1.1375 V or more), SmartReflex off.

**Not goals.** L3 scaling while awake; OFF mode; any gain with USB plugged in (CORE does not retain then); a change of default before the tests pass.

## Approaches
1. **Switch only around retention (picked).** L3 stays at OPP100 while awake, so VDD2 never moves.
2. Full L3 scaling, as Nokia and the reference port. May save power in use, but needs holds for SGX, DSS, USB, Wi-Fi. Can come later on top.
3. Automatic mode without the rate change. This is the case TI warns about. Rejected.

## Design
- `sram34xx.S`: Linux 4.1's routine that changes DPLL3's M2 with the SDRAM in self-refresh, cut to what is needed (DLL always locked, refresh rate in registers).
- `dpll3-idle.c`: `omap3_dpll3_idle_enter()` lowers M2 1 -> 2, then sets AUTO_CORE_DPLL to 1. `omap3_dpll3_idle_exit()` sets it to 0 first, then restores M2 and the refresh rate. Both with interrupts off, right around the WFI in `omap_sram_idle()`.
- Refuses (DPLL3 stays locked, as with 0043) unless all hold: switch on; CORE's next state is retention; the MPU does not go OFF; M2 is 1; no CORE functional clock; no USB OTG interface clock; no SGX, DSS, CAM, IVA2, USB host or McBSP2-4 functional clock; VDD2's "on" command is at least 1.1375 V; voltage processor 2 (SmartReflex) is off.
- Refresh rate at half the clock: `(ARCV + 50) / 2 - 50`, from the value NOLO left, for each chip select in use. Never slower than Nokia's own 0x2c7 at 97.6 MHz.
- `/sys/module/dpll3_idle/parameters/`: `enable` (default N), `stops`, `refused`.

## Accepted when
- Same boot, unplugged, SIM in: at least 2 mA less with the switch on. Less than that: drop it.
- At least 1,000 stops with checksums, none wrong, no kernel errors.
- Debian boots; Wi-Fi, Bluetooth and sound pass quickly.
- RAM boot only; first in the rescue image with the eMMC unbound.
