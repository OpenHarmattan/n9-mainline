# Idle power

Moved from `docs/HANDOFF.md` on 2026-12-29, wording unchanged.

## What ended CORE OFF early: the missing wake-up bit of the `sys_nirq` pad (2026-12-30)

**Found.** With the wake-up bit of the `sys_nirq` pad (0x480021e0, bit 14) clear, as on all our kernels so far, nearly every CORE OFF with `AUTO_OFF` ends
after 9.6 ms. With it set, every one lasts until the timer. v64d rescue, `offab-20261230-145411/`, one boot, cable out, 4 s phases in mixed order,
`sys_off_mode` parked, no pull-up on `sdrc_cke0/1`, checksums right, no reset:

| Wake-up bit | RTC alarm | CORE OFF per phase | Phases | Woke before the timer | Median asleep |
|---|---|---|---|---|---|
| clear | no | no limit | 4 | 204 of 214 | 9.6 ms |
| clear | armed | no limit | 2 | 100 of 106 | 9.6 ms |
| clear | no | one | 2 | 2 of 2 | 9.6 ms |
| **set** | no | no limit | 2 | **0 of 46** | 169, 162 ms |
| **set** | armed | one | 2 | **0 of 2** | 82, 222 ms |

- **Patch:** `c516490c1f2` on kernel branch `n9-v65d` (in the series since v66) sets the pad up in `omap3-n950-n9.dtsi`. **It works by itself** (v65d rescue,
  `offdt-20261230-152250/`, one boot, cable out, 6 s phases, `sys_off_mode` parked, checksums right, no reset). The pad reads 0x4118 after boot:

  | Phase | Woke before the timer | Median asleep | mA, 1 s samples |
  |---|---|---|---|
  | as booted | 0 of 52 (one more try ended before CORE was OFF) | 129, 192 ms | 10 8 22 10 8 16; 19 9 8 12 9 9 |
  | bit cleared by hand | 186 of 195 | 9.6 ms | 18 13 30 10 9 13; 14 16 67 21 11 12 |
  | DPLL3 stop, no OFF | - | - | 28 14 14 13 13 12; 12 12 12 14 12 12 |

  The quiet samples are 8 to 9 mA with OFF that lasts and 12 without OFF, but 6 samples a phase are too few for an average.
- Why the SoC turns back without the bit is not known: `PM_WKST_WKUP` shows only the I/O chain bit that is always set there, no wake-up source.
- **With `sys_off_mode` connected CORE OFF lasts too and is safe so far, but it saves nothing yet** (v65d rescue, `offsig-20261230-152846/`, one boot
  after a `reboot`, cable out, 6 s phases, pull-ups on `sdrc_cke0/1` removed by hand). 67 CORE OFF, none early, 7 checksums right, no failed save, no reset:

  | Phase | CORE OFF | Time in CORE OFF | mA, 1 s samples | Average |
  |---|---|---|---|---|
  | one CORE OFF, twice | 1, 1 | 3, 1 % | 12 10 10 12 10 10; 11 12 15 12 12 10 | 10.7, 12.0 |
  | ten | 10 | 29 % | 19 5 9 11 12 11 | 11.2 |
  | no limit | 23 | 60 % | 18 11 11 17 5 14 | 12.7 |
  | DPLL3 stop, no OFF | 0 | 0 % | 12 12 12 12 12 12 | 12.0 |
  | no limit | 32 | 75 % | 27 25 32 37 29 23 | **28.8** |
  | DPLL3 stop, no OFF | 0 | 0 % | 12 13 12 12 12 12 | 12.2 |

  - Two samples of 5 mA, the lowest so far, but the second phase without a limit drew 29 mA although the CPU was in its idle wait 96 % of the time.
    The extra current ended with the phase. Its cause is not known; the older runs have such phases as well (34 mA on v54, 22.5 on v58).
  - OFF ends 13.4 ms after the timer, the same with the signal parked and connected. That the TWL really cuts VDD1 and VDD2 was not measured.
  - **Longer phases** (`offlong-20261230-153727/`, same boot, checksums right, no reset; `build/off-long-sum.py` evaluates it), a sample every second:

    | Phase | CORE OFF | Average | Median | Range |
    |---|---|---|---|---|
    | no limit, 25 s | 121 | 16.1 mA | 15 | 5 to 38 |
    | DPLL3 stop, 10 s | 0 | 11.9 | 12 | 11 to 12 |
    | no limit, 25 s | 129 | 12.5 | 11 | 5 to 24 |
    | DPLL3 stop, 10 s | 0 | 12.3 | 12 | 11 to 16 |

    None of the 250 ended early. The current jumps from second to second between 5 mA and 20 to 38; it is not one steady extra load. The recorded power
    domain and clock states are the same in quiet and in high seconds, and no interrupt but the timer, I2C and the PRCM's came.
  - **Best explanation so far, not proven: each CORE OFF costs more charge than such a short sleep saves.** There were about 5 a second, none longer
    than 0.22 s. If OFF rests at 5 mA against 12, a sleep of 0.2 s saves 1.4 mAs, and the way in and out would have to cost about that much.
  - **Long sleeps: 5 mA in OFF, 4 of 4** (`offslow-20261230-154419/`, same boot, checksums right, no reset). GPTIMER1 blocked for the WFI, RTC alarm as
    the wake-up: single CORE OFF of 5.6, 4.9, 4.9, 4.9 s, current read right after the wake-up; 1 s later 11, 11, 11, 9 mA. The DPLL3 stop alone draws 12.
    The planned control, equally long sleeps without OFF, failed: 18 to 20 mA, but the trace shows that those were not the DPLL3 stop.
  - **What wakes the phone about 5 times a second: the blinking cursor of the text console** (`fb_flashcursor`, every 0.21 s, also with the
    framebuffer blanked through `fb0/blank`). Then `kcompactd` every 0.5 s, and smaller ones every second. Off with
    `/sys/class/graphics/fbcon/cursor_blink` 0 and `vm.compaction_proactiveness` 0. So all idle currents measured with the console on include it.
  - **First saving: with the cursor and `kcompactd` quiet, OFF draws about 9 mA against 12** (`offquiet-20261230-155236/`, same boot, checksums right, no
    reset, 144 CORE OFF, none early). A sample every 2 s:

    | Phase | CORE OFF a second | mA | Average of both phases |
    |---|---|---|---|
    | quiet, OFF, 12 s twice | 1.8, 1.9 | 5 5 5 18 17 10; 5 24 5 5 5 6 | **9.2** |
    | cursor blinking, OFF, 10 s twice | 4.8, 5.0 | 10 14 11 20 5; 18 11 20 9 5 | 12.3 |
    | quiet, DPLL3 stop, 6 s twice | 0 | 12 11 11; 12 11 13 | 11.7 |

    Few samples, so the 2.5 mA are rough. Estimated from these averages and the 5 mA of long sleeps: one CORE OFF costs about 1.5 to 2.3 mAs, so
    it pays only for sleeps longer than about 0.2 to 0.3 s. That is an estimate for the idle table's target residency, not a measurement.
  - **Correction, from the v66 run below: most of these 2.5 mA are not CORE OFF's.** The DPLL3 phases also had `enable_off_mode` at 0.
  - Not tested: longer runs, wake-up by keys and USB from this OFF, `reboot` after it, Debian.
- **v66 (clean series) in rescue: works, but never uses CORE OFF** (`offv66-20261230-163633/`, one boot, cable out, checksums right, no reset). Read
  back after boot: `sys_nirq` pad 0x4118, no pull-ups on `sdrc_cke0/1`, C7's residency 300 ms. A sample every 2 s:

  | Phase | CORE OFF | mA | Average |
  |---|---|---|---|
  | OFF mode on, quiet, 20 s twice | 0 | 9 9 9 12 13 9 9 9 9 9; ten times 9 | **9.7, 9.0** |
  | OFF mode on, cursor blinking, 12 s | 0 | 12 9 10 10 9 12 | 10.3 |
  | OFF mode off, quiet, 8 s | 0 | 11 12 16 12 | 12.8 |
  | OFF mode off, cursor blinking, 8 s | 0 | 12 12 13 16 | 13.2 |

  - **About 3 mA come from OFF mode without CORE OFF:** with `enable_off_mode` 1 the MPU, IVA2, DSS, CAM and USBHOST go OFF, with CORE in retention. Which
    of them it is was not separated.
  - **Why no CORE OFF:** the `menu` governor's guess never reached 300 ms (C7 used 0 times), although about half of the quiet sleeps were longer.
    It goes by the last intervals, which are mixed.
  - **So CORE OFF in idle gains nothing yet:** quiet 9.2 mA with it (v65d) against 9.0 and 9.7 without. New estimate, against 9 mA instead of 12: one CORE OFF
    costs 1.5 to 2.2 mAs, saves 4 mA while it lasts, and so pays only from about 0.4 to 0.6 s on. What the charge is spent on is not known. The
    way out takes 13.4 ms after the timer, from retention 4.6.
- Whether the oscillator stops was not measured either.
- The sections below are the way there. Their "reason open" and lists of suspects are from before this result.

### The run that led to it

**First CORE OFF with `AUTO_OFF` that lasts: 12 of 12, up to 2.8 s, before it was known which change did it** (v64d rescue,
`offgpt-20261230-143212/`, same boot as the bias cell run below, in which 367 of 388 ended early; cable out, checksums right, no reset).
The run was meant to test GPTIMER1. One CORE OFF per trial, an RTC alarm armed 3 s ahead, `sys_off_mode` parked, no pull-up on `sdrc_cke0/1`:

| Trial | Lasted | Asleep |
|---|---|---|
| GPTIMER1 may wake the SoC, as always (control) | 3 of 3, to the timer | 209 to 222 ms |
| GPTIMER1's wake-up off for the WFI (`PM_WKEN_WKUP` bit 0) | 9 of 9, to the alarm | 2.0 to 2.8 s |

- **GPTIMER1 is not the cause:** the controls lasted too.
- **New against the runs that ended early:** (1) the wake-up bit of the `sys_nirq` pad (0x480021e0, `|= 0x4000`), (2) an armed RTC alarm, (3) one CORE OFF
  per phase instead of many. It was (1), see above.
- **Our device tree does not set that bit, a gap in any case:** the pad reads 0x0118 on ours and 0x4118 on the reference; `twl4030_omap3.dtsi`, which
  the N900 includes and we do not, has the setting. `pm_io` had counted 0 after 9 minutes of uptime. So the TWL (RTC, power key, USB) probably cannot
  wake CORE by itself on our kernels, and the wake-ups seen on v54 may have been the timer's. With the bit, the alarm woke CORE from retention and from OFF.
- Not measured: current, whether the oscillator stopped, and any of this with `sys_off_mode` connected.

**It turns back only in the last step, when the whole device goes OFF** (v63d rescue, `offlast-20261230-135007/`, one boot, cable out, 4 s phases,
checksums right, no reset). v63d changes PRM registers for the WFI of a CORE OFF only (`/sys/module/pm34xx/parameters/off_last`).
`sys_off_mode` parked, no pull-up on `sdrc_cke0/1`:

| Changed for the WFI | Entries | Woke before the timer | Median asleep |
|---|---|---|---|
| nothing (first, last) | 91, 59 | 86, 55 | 9.6 ms |
| no pad with a wake-up enable, no I/O chain | 72 | 68 | 9.6 ms |
| CORE and PER only to retention, `AUTO_OFF` set | 14 | 0 | 205 ms |
| **DSS and USBHOST only to retention, CORE OFF, `AUTO_OFF` set** | 23 | **0** | 147 ms |
| `AUTO_RET` and `AUTO_OFF` both set | 70 | 67 | 9.6 ms |
| **`AUTO_SLEEP` instead of `AUTO_OFF`, all domains OFF** | 23 | **0** | 153 ms |

- So neither all domains OFF nor `AUTO_OFF` alone does it, only both together: what the TRM (SPRUGN4S, 3.5.7.4.1) calls device OFF. In the fourth row, 4 of the 23
  had not reached CORE OFF.
- With the oscillator never stopped (below), it turns back between the pads' switch to their OFF state and the clock stop. In the TRM those steps are:
  isolate the pads, shut down the analog cells, DPLL and SmartReflex domains off, SRAM LDOs off, `sys_off_mode`.
- Advisory 1.71 (pads with a pull-down wake the SoC) is for silicon 1.0 and needs a pad's wake-up enable, so it is not this.
- **Three settings of that step tried, no change** (v64d rescue, whose `off_last` also takes CM and SmartReflex registers; `offana-20261230-140550/`,
  set for the WFI only, checksums right, no reset). Early / entries: nothing 92/96 and 74/78; DPLL4's 96 MHz output not powered down (as in the dumps of
  stock and the reference) 60/63; none of DPLL4's outputs powered down 79/83; DPLL2 told to stop, not to lock, 65/69; both SmartReflex units in
  forced idle 48/52; the last three together 60/63. That the values were in force at the WFI was not read back.
- **Not the bias cell of the MMC1/SIM pads** (v64d rescue, `offpbias-20261230-142531/`, one boot, cable out, 4 s phases, checksums right, no reset).
  Nokia's `omap3_pm_init()` clears bit 9 of `CONTROL_PBIAS_LITE` (0x48002520); ours and the reference (in rescue) have 0x201. Early / entries with 0x201:
  55/58, 103/109, 69/73; with 0x001, read back before and after each phase: 81/86, 59/62. Always 9.6 ms. `CONTROL_WKUP_CTRL`, which Nokia changes
  in the same place, already reads 0.
- **Correction: the reference port's lasting CORE OFF was never seen on this phone.** The figures are from its author's documentation, apparently another
  phone. Here its run 1 had no CORE OFF and runs 2 and 3 reset the phone. Only stock is known to rest in OFF on this phone, so "it works under
  Harmattan but not in rescue" is not shown for any one kernel. Not tried: our kernel with OFF under Debian, or in rescue with more drivers.
- **GPTIMER1 and GPTIMER12 had not been ruled out as wake-up sources before the run above** (GPTIMER12 still is not). In the run "with only GPTIMER1 allowed" (`offcause-20261230-112637/`)
  `PM_WKEN_WKUP` was set to 1 but read back 3, and `PM_MPUGRPSEL_WKUP` 0x103: GPTIMER12 stayed on too. Stock's register has both on as well (0xb),
  and neither timer shows a wake-up status when CORE OFF ends early.

**`AUTO_OFF` alone ends it, not the wire to the TWL** (v62d rescue, `offsplit-20261230-122407/`, one boot, 6 s phases, checksums right):

| Phase | CORE OFF | Woke before the timer | Median asleep |
|---|---|---|---|
| as is, first and last | 125, 63 | 119, 60 | 9.6 ms |
| pad of `sys_off_mode` in safe mode with a pull-up (0x011f), so the TWL never sees it | 97 | 91 | 9.6 ms |
| `SEL_OFF` 0: OFF command over I2C4, OFF voltage = retention's (0x1e) | 96 | 92 | 9.6 ms |
| retention's setting (`off_skip` 4), the control | 33 | 0 | 173 ms |

- So the TWL, its scripts and the signal are not the cause. What is left is what the SoC does only in device OFF: DPLL, SmartReflex and
  EMU domains off, pads in their OFF configuration, wake-up LDO down (TRM 3.5.7.4.1). The sleep is always 9.58 to 9.64 ms.
- **Both new settings are safe for further tests:** the early end shows without any supply being cut.
- **Not the SHA1/MD5 unit** (v61d, `offsha-20261230-121356/`): our kernel left its clock on and it never went idle (`CM_ICLKEN1_CORE` and
  `CM_IDLEST1_CORE` bit 27); the reference has it off. Off and idle, still 81 of 86 and 243 of 256 early; clock on again 108 of 114.
- The registers and pads that still differ from the reference's dumps: 17 pad words (mostly wake-up enables, SDRC CKE pulls), the VP
  settings, the ABB LDO's setup, some PER interface clocks. None tested yet. Same code in both: `sleep34xx.S`, `cm3xxx.c`, and
  `control.c` but for a comment.

- **Starting from RAM is probably not the reason:** the reference port is started from RAM too, and its author measured CORE OFF that lasts under
  Harmattan (not on this phone, see the correction above).
- **Stock's registers do not explain it** (read under Harmattan, screen on, USB in, `stock-regs-20261230-123527/`; all runs below on v62d rescue,
  cable out, pad of `sys_off_mode` parked, 4 s phases, checksums right, no reset). Every phase ended early after 9.6 ms, as without the change:

  | Set as stock | CORE OFF | Woke before the timer | Log |
  |---|---|---|---|
  | nothing (first, last) | 66, 61 | 62, 59 | `offstock-20261230-124355/` |
  | all of the next six rows | 64 | 61 | same |
  | USBHOST and TLL clocks and dependencies off (USBHOST OFF) | 27 | 26 | same |
  | the same for DSS (DSS OFF) | 102 | 97 | same |
  | unused interface clocks off | 52 | 49 | same |
  | automatic idle of the modem bridge, USIM's bit | 70 | 66 | same |
  | EMU and IVA2 in automatic idle, PER wakes with CORE | 68 | 65 | same |
  | ABB LDO's control bit off (stock's value is not known) | 80 | 76 | same |
  | `sdrc_cke0/1` without a pull-up | 42 | 41 | `offcke-20261230-131521/` |
  | that and the six groups | 59 | 56 | same |
  | that, oscillator never stopped (`AUTOEXTCLKMODE` 0, not stock's) | 87 | 82 | same |
  | that, `PRM_CLKSETUP` 60 ms (not stock's) | 60 | 58 | same |
  | IVA2's resets 1 and 2 released, boot mode idle | 70 | 66 | `offvp-20261230-132827/` |
  | both VPs loaded with the ON voltage (ours read 0) | 81 | 77 | same |
  | everything together | 65 | 63 | same |

  - **The oscillator never stops in these entries, now measured:** with 60 ms of `PRM_CLKSETUP` they still took 9.6 ms, while the retention
    entries got longer (270 ms at most instead of 210).
  - No trace of a cause afterwards: `PRM_RSTST` 0 (no reset), no voltage controller error in `PRM_IRQSTATUS_MPU`, no wake-up event left.
  - The VPs' voltage and the DSP's start were already there in the first phase of the last run, from the trial with the cable in.
  - Not tried: stock's VC commands and channel setup, the VPs' gains and limits, `VOLTSETUP1`, DPLL2 and DPLL5 rates, PER wake-up groups.
- **To fix in any case: the pull-ups on `sdrc_cke0/1`** (pads 0x48002262 and 0x48002264 read 0x0118). Nokia's board file sets both to mode 0 without a
  pull ("Ensure SDRC pins are mux'd for self-refresh"), and so does the reference port, which names advisory 1.40. In a CORE OFF that lasts, they could
  end the SDRAM's self-refresh and lose its contents. Not seen so far, as no OFF got that far. Not in the patch series yet.

### The runs before that

Two runs in rescue, cable out, eMMC not mounted. All checksums right, no failed secure RAM save, no reset.

- **Not the wake-up sources** (v59d, `offcause-20261230-112637/`): with only GPTIMER1 allowed to wake the SoC and no pads, 62 of 64 CORE OFF
  entries still ended early, after 9.6 ms. As is: 96 of 102 and 49 of 52. The phases "irq" and "all" say nothing (CORE never slept),
  and "deps" and "emu" neither: their settings did not stick.
- **Not the debug domain (EMU), but it is a real fault.** On v59d EMU was ON at the CORE OFF entries. It is OFF until the first MPU OFF, and
  after that `CM_CLKSTCTRL_EMU` reads 2 (forced on), probably set by the ROM code. The TRM feeds EMU from VDD3, which must sleep for
  VDD1 OFF. Nokia puts the register back after every MPU OFF, our kernel only saves and restores it around CORE OFF.
  **v60d** (v59d + the same in `omap_sram_idle()`) keeps EMU OFF (0x100) at the CORE OFF exits (`offemu-20261230-113702/`), yet **344 of 362
  entries ended early**, again after 9.6 ms. 2 s samples in the 20 s phase: 8 to 51 mA. No run without the patch in that boot, so
  whether it saves anything is not known. Committed on the kernel branch `n9-v60d`, not in the patch series yet.
- **Not IVA2, SGX or CAM:** all three read OFF once OFF mode is allowed (v60d, live, cable in, limit 0).
- **The reference kernel (6.18, `build/reference/zImage-n9-reference`) in the rescue shell gave no answer, and the phone went dark.
  Do not repeat this run without a new reason and the owner's OK.**
  - Run 1 (`offref-20261230-115418/`): no CORE OFF at all, 25 times MPU OFF with CORE in retention. It refuses CORE OFF while IVA2 is not
    OFF, and leaves IVA2 to Harmattan's DSP driver. Checksums right, 18 to 26 mA with OFF mode on. EMU gets stuck on there too
    (`CM_CLKSTCTRL_EMU` 2, 0x103).
  - Run 2, same boot, IVA2 put into OFF by hand (`PM_PWSTCTRL_IVA2`, `CM_CLKSTCTRL_IVA2`; it read OFF, and so did SGX and CAM with OFF mode on):
    **the phone reset by itself after the cable was pulled,** by the owner's guess after 5 to 10 s or more. The first OFF phase starts about
    11 s after the unplug, so whether CORE OFF did it is not known. It began to start Harmattan, then went dark. Plugging in the cable a few minutes
    later was enough to start it (charging screen). No log: the test ran from RAM, and the phone did not come back in rescue.
  - Checked afterwards in v60d rescue, OFF disabled (`health-20261230-120044/`): boots normally, battery 100 % and 4.15 V, the TWL's dump is the
    same as after the cold start of v59d. pstore is empty, so the reset left no log.
  - The reference's `NOTES.md` says that a TWL that switches itself off stays off until USB is plugged in (`STARTON_SWBUG` clear). That fits
    the dark phone, but is not proven.
  - **Run 3, cold start, with the pad of `sys_off_mode` parked** (it read back 0x011f with the cable in), IVA2 off by hand as in run 2: **reset again,**
    by the owner's estimate about 40 s after the unplug. The first OFF phase starts at about 43 s, so CORE OFF is the main suspect, not
    proven: the light signals before it were not counted. Harmattan started normally this time. No log. If it was CORE OFF, the supplies
    being cut through that wire is not what resets the phone.
  - **Two resets in two tries with IVA2 off by hand, none without (run 1, no CORE OFF).** IVA2 and CORE OFF are not separated.
  - Not known: the cause of the reset, and why the start after it failed. This kernel loads Nokia's TWL scripts, as v58 and later do.
- **For later tests without the cable:** let the phone show when each phase starts (light or vibration), and wait 30 s before the first OFF.
  A reset without the cable starts Harmattan, and the log in RAM is most likely lost.

### From the PC, before those runs

Compared: Nokia's source (github.com/harmattan/kernel-plus-harmattan),
the reference port, TI's TRM (SPRUGN4S) and errata (SPRZ319F), and the logs so far.

- **The OFF signal works on this phone with stock.** Nokia's source uses `SEL_OFF` with `AUTO_OFF` by default (`voltage_off_while_idle` is 1),
  and stock was in CORE OFF 97-98 % of the time at about 3 mA (`stock-power-20261220-163052/`). So OFF over I2C4 is not Nokia's way.
- **Our SoC probably never gets as far as `sys_off_mode`** (from timing, not measured). The reference port's wake-ups from CORE OFF (its
  `docs/power.md`: 16.8 and 23.3 ms) fit `PRM_CLKSETUP` + `PRM_VOLTSETUP2` + about 10 ms. Ours take 9.6 ms in all (315 cycles of
  32 kHz), so neither the clock nor the voltage was off. In the TRM (3.5.7.4.1) the signal comes after all domains are OFF and
  the DPLLs are stopped.
- For VDD1 OFF, TRM table 3-81 wants all domains of VDD1 and VDD2 OFF, all DPLLs stopped and VDD4 off; retention wants less. Which of
  these holds at our WFI is not known.
- **Unlikely, not excluded:** DSS and USBHOST are still ON when the MPU goes to sleep and follow it, because of their dependency on it.
  Nokia's code allows CORE OFF only with both OFF already. The reference port has them ON as well, and its OFF lasts. The phase
  "nodomains" on v55d cleared only their wake-up enables, not that dependency.
- Not the cause, from reading: the pads of `sys_off_mode` and `sys_clkreq` and the signal's polarity (the same in the register dumps of
  both kernels, 2026-12-20), and advisory 1.71 (pads with a pull-down wake the SoC: silicon 1.0 only, this is 1.2).

## v66 on Debian, OFF disabled (2026-12-30)

**No new kernel errors against v59.** Cable in for all of it, OFF mode never enabled. Logs: `v66-debian-20261230-164207/`, after `reboot`
`v66-debian-20261230-164535-reboot/`.

- Cold start and one `reboot`: no failed service, charging, Wi-Fi scan (9 networks), Bluetooth up, both sound cards, 4 HSI devices. The `reboot`
  came back by itself through NOLO, with a clean shutdown in pstore.
- Load at 300, 600 and 800 MHz, then 9,422 rate changes: 110 checksums, none wrong.
- Touch: 13 touches, X 0 to 466 of 479, Y 2 to 853 of 853, no lost events.
- Two quiet speaker tones: heard and clean (owner), amplifier off afterwards, no audio or DMA warnings (`audio-20261230-165503/`; its "FAIL: by ear" is only
  the unanswered question).
- `st-accel` failed with -121 on the second boot, as before on this phone.
- **Not tested:** a Wi-Fi or Bluetooth connection, vibration, calls, running without the cable, OFF mode. The vibrator KUnit tests were not run
  again, as its code did not change.

## v67 to v72, first system suspend: the resets of the dry run, solved (2026-12-30)

**Solved in v72: three causes, all of them I2C use without a clock in the last suspend phase.** The step was repeated with `panic_on_oops` and `pm_print_times`
(`v67-20261230-172648-dry-diag/`), and the panic left its log in pstore:

- `48060000.i2c` (the third I2C controller) is the first one in the noirq phase: `Unhandled fault: external abort` in `omap_i2c_runtime_suspend()`, called by `_od_suspend_noirq()`.
- From the code: `i2c-omap` calls `pm_runtime_force_suspend()` in noirq while it holds a runtime PM reference. That suspends and idles the
  device but leaves its status "active", so `_od_suspend_noirq()` suspends it again, now without a clock. This is mainline code, not one of our patches.
- `scripts/test_od_noirq.py` shows the same double suspend on the PC (fails on v67, passes on v68). v68 skips devices that are idle already.
- Second bug in the same log, not fatal: `omap3-rom-rng` sets its runtime PM callbacks only for system sleep, so suspend disables a clock that is off
  (`rng_ick already disabled`), and from the code resume leaves it on.
- **v68 is no good, do not use it:** it made them real runtime PM callbacks. The N9's ROM refuses the init call (`HW init failed: 1`), so the RNG gave
  nothing and SSH answered only after 226 s (`v68-20261230-182012-boot/`). Without the init v67 reads 64 KiB that gzip cannot shrink. v69 removes the callbacks:
  clean boot, `crng init done` at 0.6 s (`v69-20261230-182525-boot/`).
- v69, cable in: `devices` returned 0; `platform` passed twice and reset the phone twice. The second reset left its log (`v69-20261230-185445-dry-diag/`):
  the 10 s poll of the charger (`bq2415x_timer_work`) read its chip over I2C2 after the controller was suspended. The I2C controllers themselves suspend and resume now.
- v70 moves that poll to the freezable workqueue: `platform` passed 6 of 6 (`v70-20261230-185756-dry-diag/`). Then `suspend-test.sh dry` reset the phone in
  `platform` (`suspend-20261230-190057/`): the USB PHY's ID poll (`twl4030_id_workaround_work`, once 1 s after the PHY's power-on, so soon after a resume) did the same on I2C1.
- v71 moves this poll too, and lets `i2c-omap` refuse transfers in suspend (warning and error instead of an abort). Its first boot had no USB (`no UDC` on the screen), which is an older bug and
  not v71's: see v72.
- v72: **the rare boot without USB** (also v46a on 2026-12-23). The screen showed that `twl4030-usb` had no driver. The TWL regulators probe in parallel; if they come later,
  the PHY driver turned `-EPROBE_DEFER` into `-ENODEV` and was never tried again. From the photo and the code; the fix is not proven, as the failure is rare: 6 of 6 boots of v72 had USB
  (`usb-boots-20261230-191650/`).
- **v72, cable in: the full dry run passed 3 of 3**, five levels each, checksums right, no refused I2C transfer (`suspend-20261230-191509/`, `-191542/`, `-191615/`).
- **First real sleep (v72, `ret 1 --cable`, `suspend-20261230-191639/`):** 9 s, woken by the RTC alarm (irq 23), checksum right. CORE stayed ON, as expected with the
  cable in, so the script says STOP.
- **Suspend to retention works (v72, `ret 3`, cable out, `suspend-20261230-200530/`):** 3 of 3 sleeps of 10 s, CORE in retention each time, woken by the RTC alarm, checksums right.
  11 to 12 mA in the gauge's first reading after each sleep.
- **The watchdog resets the phone in suspend, cable in** (v72, `wdt ret --cable`, `v72-20261230-201213-wdt-cable/`): USB gone at 20:12:18.5, the boot ROM on USB at 20:12:45.7, so about
  27 s, before the alarm at 45 s. pstore empty and `PRM_RSTST` 0 afterwards. With the cable out the owner saw a restart after
  about 70 to 80 s, by feel, and in a repeat the steady LED of a boot about 45 s after the flash. With the alarm moved from 45 to 90 s (`wdt ret --late`)
  it was 92 s.
- **So with the cable out a sleeping phone comes back only with the alarm, not with the SoC's watchdog.** Timed by the owner, no log.
- **v73** (`n9-v73`) therefore also keeps the TWL's watchdog running in suspend (30 s, in the power chip), with the same switch; mainline stops it. Maemo Leste has a patch (0021) that
  keeps it running too. Boots cleanly, dry run passed
  (`v73-20261230-203937-boot/`, `suspend-20261230-204039/`). **`wdt ret --late` on v73, cable out: 93 s, so again the alarm.**
- **Explained: without a cable the phone stays off after a watchdog reset, until the alarm starts it.** `build/wdt-awake.sh` (v73, cable out, awake, screen counting, feeders stopped, alarm after 90 s):
  dark after about 25 to 30 s, and it started again about a minute later (seen by the owner, no log). With the cable in it restarts at once. What switches it off is not known.
- **So the watchdog works as the net in suspend:** if none had fired, the alarm would have woken the running system, as in `ret 3`, and the script would have said FAIL. A phone that does
  not wake up ends switched off after about 30 s, not asleep for good. Not tested: starting it with the power key in that state, and which of the two watchdogs fires.
- **First suspend to CORE OFF (v73, `off 1 --parked`, cable out, `suspend-20261230-205350/`):** 10 s, MPU, CORE and PER each OFF once, woken by the RTC alarm, checksum right, no kernel error.
  8 mA in the gauge's first reading. `sys_off_mode` was parked, so no supply was cut.
- **`off 3 --parked`, same boot, after a replug (`suspend-20261230-205629/`): not a clean pass.** 3 of 3 OFF, woken by the RTC, checksums right, but:
  - `unbalanced disables for VUSB1V5`, `1V8` and `3V1` in the second sleep. The `ret 3` of `suspend-20261230-200530/` had them too, overlooked then. Cause: `twl4030-usb` marks itself powered at each
    system resume, also when it was off before. Fixed in v74; the script now stops at any new kernel warning.
  - The first gauge reading after each sleep was 145, 146 and 165 mA, against 8 to 12 before. Not explained: the `ret 3` had the USB error too and read 11 to 12.
- **`off 3 --parked` on v74, new boot (`suspend-20261230-210430/`): 3 of 3 OFF, RTC, checksums right, no USB error any more.** First gauge readings 67, 138, 144 mA.
  - **The script lit the panel.** It keeps `console_suspend` off, so the kernel switches the text console at each wake-up, and that turns the panel on: before the sleeps
    17, 51, 64 mA; `dpms` read On after the test; the panel draws about 50 mA. The script now detaches the console from the screen and stops if the display is on.
- **The 138 to 165 mA at wake-up are the wake-up itself, not the sleep** (v74, display off, `suspend-20261230-211022/` 3 sleeps, `-211519/` 8 sleeps, all in OFF, checksums right,
  no new kernel warning). The gauge has a new value about once a second, and the script reads it 0.41 s after the kernel is back. Over the 8 sleeps the gauge's update drifts
  through that window: an update from before the wake-up, or in its first 0.1 s, reads 8, 12 and 8 mA; later ones 102, 144, 144, 145, 149; the one after that 48 to 58. So a single
  reading at wake-up says something about the sleep only if the `GAUGE` line shows that it is older than the wake-up.
  - By the two readings that qualify, a parked OFF sleep of 10 s draws about 8 mA. The goal is 5. Not yet compared with retention in the same way, and not with the supplies cut.
- **The watchdog also gets the phone out of OFF** (v74, `wdt off`, parked, cable out, 2026-12-30 21:16): the phone restarted by itself, seen by the owner and as a new boot on the PC. The alarm was
  due at 45 s, so it is the watchdog's reset plus the start by the alarm, as in retention. The time was not measured.
- **First suspend to CORE OFF with `sys_off_mode` connected** (v74, `off 1`, cable out, `suspend-20261230-212249/`): MPU, CORE and PER OFF once, woken by the RTC, checksum right, no kernel
  warning. The gauge's reading was about 0.25 s older than the wake-up: 7 mA. That the TWL really switched VDD1 and VDD2 off was not measured.
- **The watchdog gets the phone out of that state too** (v74, `wdt off --connected`, cable out, 2026-12-30 21:24): restarted by itself, seen by the owner, new boot on the PC, clean start of v74 after it.
- **15 sleeps to CORE OFF in a row, `sys_off_mode` connected: 15 of 15** (v74, `off 15`, cable out, `suspend-20261230-213212/`): each woken by the RTC, checksums right, no kernel warning but
  the display's. In 9 of them the gauge's reading was older than the wake-up: 7 mA eight times, 6 once, so **a sleep of 10 s draws about 7 mA, above the goal of 5**.
- **The power key wakes the phone from CORE OFF** (v74, `key`, cable out, `suspend-20261230-213522/`): awake after 8 s, the alarm was set to 20 s; the kernel counted two key interrupts, press and
  release, and the checksum was right. The delay from press to wake-up was not measured. In the try before it (`-213352/`) the kernel saw no key press and the alarm woke the phone.
- **Plugging the cable in wakes it too** (v74, `usb`, `suspend-20261230-213637/`): awake after 9 s, alarm at 20 s, checksum right, and the USB network came back by itself.
- **OFF 7 mA, retention 12 mA, same boot** (v74, `ret 8` in `suspend-20261230-214025/`, `off 15` in `-213212/`, `sys_off_mode` connected and the DPLL3 stop on in both, 10 s each). Only gauge readings from
  before the wake-up count: retention 12, 12, 12 (two more at the edge: 13, 12), OFF 7 eight times and 6 once. So OFF saves 5 mA, as much as on stock (8 against 3), but **the goal of 5 mA is
  missed by 2**, and in both states the phone draws about 4 mA more than stock. The cause is not known. The 5 mA measured before in idle were sleeps of 5 s on another kernel.
- **`reboot` after 18 suspends to CORE OFF in one boot** (2026-12-30 21:40): back in v74 rescue after 40 s, no new messages, OFF disabled.
- Total: 37 suspends to CORE OFF with a check afterwards (18 parked, 19 connected; the two watchdog tests not counted), no wrong checksum, no missed wake-up, no unexplained reset. 4 of them ran on v73, 33 on v74.
  The longest was 20 s. Not tested: Debian.
- **No suspend longer than about 30 s yet: the TWL5031's watchdog cannot be stopped** (v74, 2026-12-30). `long 120`, cable out, restarted instead of waking up (owner; after more than 2 minutes, so with the alarm).
  - Same reset with the cable in and no sleep: `pm_test` `core` with 45 s, about 25 s in, by the PC's USB log. Then awake, with the watchdogs closed by their feeders (magic close): both stopped, reset after 29 s;
    only the OMAP's stopped, alive after 41 s; only the TWL's stopped, reset after 29 s. The driver calls it `inactive` all the while.
  - The register (`WATCHDOG_CFG`, 0x5e at 0x4b) reads as a countdown in seconds. Writing 5 sets it to 5, **writing 0 is ignored**: 0x1b, then 0x1a, 0x19.
  - Known to Nokia, by the message of Maemo Leste's patch 0021 (Sebastian Matkovich): their 2.6.32 logs "TWL5031 WDT can't be disabled. Automatic WDT refresh started". The patch keeps feeding it while
    the phone is awake; it does nothing about suspend.
  - So something must feed it at least every 30 s in suspend too. Not decided how; idea: a timer wakes the SoC for a moment and `suspend_again` feeds it without resuming the devices.
  - The 37 sleeps are not affected, they were shorter. The statement at v73 that mainline stops this watchdog is wrong for the N9: it only writes 0.
- **v75 feeds it in suspend** (`n9-v75`, 140 patches; [design](../superpowers/specs/2026-12-30-n9-suspend-watchdog-design.md)). `twl4030_wdt` reads the counter back after writing 0 and so knows that it still runs.
  In suspend GPTIMER1 wakes the SoC every 25 s, only the late phases of the drivers run, the watchdog is fed, and the phone sleeps on. All of this so far in rescue with the **cable in**, where CORE stays on:
  - Awake with both watchdogs closed: alive after 41 s (v74 reset after 29 s). Boot clean (`v75-20261230-222015-boot/`), dry run passed (`suspend-20261230-222206/`).
  - **60 s asleep, no reset** (`long 60 --cable`, `suspend-20261230-222325/`): 3 sleeps with 2 feedings between them, woken by the RTC alarm, checksum right.
  - **Each feeding keeps the phone awake for about 12 ms** (sum of the kernel's four late phases, 11.1 and 10.4 ms, and the time between them), the limit was 30. It was about 260 ms with the
    200 ms wait of the USB driver, which now comes later, when the PHY is on.
  - The design's test `pm_test` `core` for 45 s was not done: it waits with interrupts off, so nothing can feed the watchdog. The 60 s sleep takes its place.
  - **v75 and v76 lost the phone: do not sleep with them.** An alarm close to a feeding (v76, `feed 15 --cable`, 2026-12-30 22:30) did not wake it in sleep 4, nor did the power key or a replug, and it was never
    reset. The owner had to open it and take the battery out.
  - **Cause, proven on v77d** (`live-20261230-230950/`, sleep 8 of 15): `twl-core` disables the TWL's interrupt for the whole suspend. If it comes during the short time awake, the handler only masks it: it is not
    counted, so the check for wake-ups before the next sleep saw nothing, and a masked line cannot wake the SoC. Alarm, key and cable all use that line. In the log: ITR bit 7 set, MIR bit 7 set, the count unchanged.
    The review and the PC tests had both missed this case; it is in `scripts/off-host/suspend_again_test.c` now.
  - **Fixed in v78:** a wake-up interrupt that is disabled and masked has come, so the phone does not sleep then, not even the first time.
  - **`pm_debug/suspend_max_sleeps`** (LOCAL, v77d and v78): the phone resumes by itself after that many sleeps. Tested with 2: awake after 50 s, 60 s before the alarm; and it brought the phone back after the lost
    alarm above (76 s). `suspend-test.sh` refuses sleeps without the OMAP watchdog on kernels that lack it.
  - **v78, cable in: 15 of 15 sleeps woke up on time** (`feed 15 --cable`, `live-20261230-231904/`; dry run `live-20261230-231706/`). In sleeps 2 and 3 the alarm came during the feeding, the case that lost the phone,
    and the kernel said `IRQ 23 came during suspend, resume`. That is 2 hits, not the 10 the design wanted. Not tested on v75 to v78: anything with the cable out, so no CORE OFF with a feeding, and Debian.
  - v76 (`n9-v76`, 141 patches) = v75 and a fix for a deadlock in `bq2415x` after a charger fault, which made each later suspend fail after 20 s (`suspend-20261230-222441/`).
  - **Open: charging stops after a 60 s sleep with the cable in** (2 of 2): `Battery overvoltage protection` right after the wake-up, then off until the next boot. Probably a false alarm, not proven: the
    chip's 32 s timer runs out in the sleep and resets its voltage. The owner decides how the driver should react.
- Also seen, not fatal: `WARNING: omap_overlay.c:123` when the display suspends. Not looked into.
- Not the cause, from the code: the 32 kHz counter's clock, which its driver holds itself.

First run, before the cause was known: v67 rescue, cable in, `suspend-test.sh dry` (`pm_test`, no real sleep), all OFF switches at 0. The boot was clean
(`v67-20261230-171916-boot/`: no new errors against v66). Times are from the PC's USB log:

- `freezer` passed. `devices` passed as far as the USB log shows: USB gone for 5.5 s, then back.
- `platform` (late and noirq suspend of the devices) started at once after that. The phone never answered again and restarted 29.3 s later, which fits the SoC's
  watchdog (30 s, kept running by `wdt_in_suspend`); not proven. It came back in NOLO's USB mode, and the waiter loaded v67.
- No log: `/sys/fs/pstore` was empty after the reset (`v67-20261230-172209-dry-reset/`), so a watchdog reset may lose the RAM.
- Whether v66 does the same is not known, as no kernel here was suspended before.

## v59, activate all TWL resources at boot (2026-12-29)

**Works in rescue (v59d, OFF disabled, one `reboot`).** Debian ran it once, see below. From the review of v55 to v58. After `reboot` on v58, VDD1, VDD2, VPLL1, VIO, the
internal supplies and the clocks stay in the state "warm reset" (0xf) that Nokia's warm reset script sets, and not in "active" (0xe)
as after a cold start (`v58-20261229-210823/twl.txt`). What VDD1 and VDD2 do in that state when the CPU rate changes is not known.
Nokia's driver broadcasts "active" to everything at each boot; v59 does the same on the N9. On the phone, no
resource is left in "warm reset" after a `reboot`, and all read the same as after a cold start: "active", or off for the unused ones
(`v59-20261229-213619/` cold, `-213749/` after `reboot`).

Load after that `reboot` (`v59-20261229-213749/rate-load.txt`): 8 s each at 300, 600, 800 and again 300 MHz, then 10 s with 9,485
rate changes. VDD1 reported by the regulator framework: 1.0125, 1.2 and 1.325 V (not measured). 56 checksums, none wrong, no kernel
error. The cable was out for most of it.

Also from the review: at boot the scripts are loaded about 1 s in, but the kernel sets the polarity of `sys_off_mode` only at
`late_initcall`. In between it depends on NOLO. Every start so far was fine.

**Debian on v59, OFF disabled** (`v59-debian-20261229-214145/`; found in the logs on 2026-12-30, that session did not write it down): it booted,
no new kernel errors against v52, Wi-Fi scan (9 networks), Bluetooth up, touch events, both sound cards, modem probe
(`modem-20261229-214433-probe/`). 300 to 800 MHz and 9,281 rate changes: 110 checksums, none wrong. **Open:**
- The quiet tones were played without errors (`audio-20261229-215854/`) and the owner heard them. The "n" in the log is only the
  unanswered question.
- The `reboot` test has no log. The owner thinks that the phone came back, and on 2026-12-30 it was found running Harmattan.

## v58, Nokia's scripts for the TWL5031 (2026-12-29)

**The scripts work and every reset is safe, but CORE OFF still ends at once and saves nothing.** v57 + 4 patches: Nokia's sleep, wake-up
and warm reset scripts and the sleep state of 22 supplies (VDD1, VDD2 and VPLL1 off, the LDOs active), and the regulator driver leaves those states alone. OFF stays
disabled at boot.

- **Safe (v58d: v58 + the switches of v55d + a read-back of the TWL, cable in, OFF disabled):** the TWL holds all scripts as written
  (`v58-20261229-210731/`). `reboot`: back in NOLO after 6 s, and the TWL's state shows that the warm reset script ran (`-210823/`).
  Watchdog of the SoC (feeder stopped): came back by itself, into Harmattan, as NOLO skipped its USB mode. `poweroff` with the cable
  in: stayed off for the 30 s watched, and started with the power key (`-211433/`). One try each. The LDOs read back 0xe, not the 9
  that Nokia's kernel and ours write; 0xe is the code for active.
- **CORE OFF with the scripts and the OFF signal** (`offladder-20261229-211903/`, one boot, cable out): 954 entries (limits 1, 10, 100,
  then none), 8 checksums right, no failed save, no reset. No limit, 26 s phases: 13.5 / 22.5 mA against 12.4 / 12.2 with only the
  DPLL3 stop. **114 of 120 traced entries still ended early, after 9.6 ms.** `PRM_VOLTSETUP2` reads 97 now, as Nokia's.
- **What the 9.6 ms are:** not `PRM_VOLTSETUP2`, as assumed on v55: that went from 312 to 97, `PRM_CLKSETUP` from 328 to 113, and the
  9.6 ms stayed. Without the signal, OFF ended 20.0 ms after the timer on v55d, which is `PRM_CLKSETUP` (10 ms) plus about the same
  10 ms. So the 9.6 ms look like the way back from CORE OFF alone, without a restart of the oscillator: the SoC turns back in the
  middle of going OFF, about when `sys_off_mode` is asserted. What makes it do that is open. The scripts are not the answer.
- Not tested: wake-up from OFF by RTC, keys and USB, `reboot` after OFF, both on v58; Debian.
- **Checked against Nokia's own source,** not only the reference port: `scripts/test_twl_n9.py` compiles our tables and compares
  the bytes with those of `arch/arm/mach-omap2/nokia-twl4030.c` (github.com/harmattan/kernel-plus-harmattan). All the same; only
  the order in which the scripts are loaded differs, as this driver wants wake-up before sleep.
- **Before v58 the TWL has no scripts at all:** its four sequence pointers read 0x3f, the end mark (read on v57d, phone on).
- **Which resets run the sleep script** (TRM SPRUGN4, `PRM_POLCTRL`): only a cold reset clears that register, and then
  `sys_off_mode` is active high, so its idle level tells the TWL to sleep. That explains the dead phone of the reference port:
  mainline's DPLL3 reset is a cold reset.
  - `reboot`, panic and SysRq-B: global software reset since v51, a warm reset. Polarity kept.
  - Watchdog of the SoC: warm reset. Polarity kept.
  - Power-off (DEVOFF) and the TWL's watchdog: the TWL cuts the power itself. From the code, not from a TWL manual.
  - **Left:** a panic before `omap3xxx_prm_init()` still uses the DPLL3 reset, and the TWL may still hold the scripts from the
    boot before.
- **Not to do:** `reboot` from v50 or older after v58 without a power-off in between. Those use the DPLL3 reset, and the scripts
  may survive a warm reset. Whether a power-off clears them is not known.
- Nokia's driver also broadcasts "all resources active" at boot; v58 does not, see v59.

## v56 and v57, oscillator start-up time; Nokia's idle table does not fit (2026-12-29)

- **v56** = v55 + the oscillator start-up time from Nokia's board files (`PRM_CLKSETUP` 113 instead of 328, read back) + Nokia's
  cpuidle latencies and residencies for the N9 (read back in sysfs). Run as v56d, v56 + the switches of v55d.
- **Nokia's table made idle much worse, so it is out again (v57).** Same run as on v55d (30 s phases, no limit, no OFF signal):
  no CORE OFF at all, CORE in retention 26 / 20 % without OFF (v55d: 97 / 94 %), 17.5 / 18.4 mA there and 16.5 / 16.5 with OFF
  allowed (`power-20261229-203119/`, against `-201013/`; two boots, so compare the shares, not the currents).
- **Why:** C3 to C7 ask for 29 to 99 ms there, more than a tick (10 ms). Our `menu` governor guesses from the last idles, takes
  C1 or C2 for a short guess and keeps the tick: over 400 such idles per phase instead of about 30. The kernel's own count
  says that C3 was too shallow in 5,380 of 6,531 cases. Nokia's kernel took the deepest state that the next timer allowed
  whenever CORE and PER were idle, and the reference port copies that (`chip_idle_deepest`).
- **v57** = v55 + the start-up time only. Run as v57d (v57 + the switches), OFF signal left out, no limit, 30 s phases, one boot
  (`v57-20261229-203317/`, `power-20261229-205753/`): CORE OFF 12.6 / 14.1 mA against 13.5 / 14.2 with only the DPLL3 stop, on
  average **0.5 mA less** (v55d: 1.1). The spread within the OFF phases is 3-5 mA, so the shorter wake-up shows no gain, and the
  goal of 3 mA is missed. 233 CORE OFF entries, 6 checksums right, no failed save, no reset. Without OFF, CORE is in retention
  94 / 97 % of the time again.
- Quiet samples are again 10 mA with OFF and 13 without; peaks up to 26 mA use up the gain. What causes them is not known.
- `PRM_VOLTSETUP2` still read 312, not Nokia's 97 (v56d, before any OFF): the kernel writes it only at a CORE OFF with the OFF
  signal, which these runs left out. So 97 is not confirmed.
- Not tested on v57: one CORE OFF per phase, wake-up by RTC, keys and USB, Debian. The voltages are not lowered below retention
  in any of these runs.

## v55, DPLL3 stop with the MPU OFF, drivers after OFF (2026-12-29)

v54 + 4 patches, for the likely causes of the extra current of v54. Rescue image (build `ffa4aff7cb03ae3f`), eMMC
unbound, modem off. Debian has not run v55.

### On the phone: CORE OFF ends at once, because of the OFF signal to the TWL

- **Something wakes the phone right after nearly every CORE OFF.** Of 231 entries, 220 ended with the timer not due yet (often
  50-200 ms left), no pending interrupt and no wake-up status, always after 9.6 ms (see v58 for what that is). The governor then usually picks CORE OFF again. Idles with CORE in retention last until the timer, up to
  220 ms (`build/hw/power-20261229-193645/`, also `-193027/`; both with the `trace` option of `power-log.sh off`).
- **The cause is `AUTO_OFF` in `PRM_VOLTCTRL`,** which with `SEL_OFF` asserts `sys_off_mode`, the TWL's sleep input. A
  diagnostic kernel (v55d: v55 + switches, branch `n9-v55d`, not for main) left out one part of the OFF setup at a time, 6 s
  each (`offwake-20261229-194315/`):

  | Left out for CORE OFF | Entries | Median asleep | Woke before the timer |
  |---|---|---|---|
  | nothing (two phases) | 75, 66 | 9.6 ms | 72, 64 |
  | PER waking up with WKUP (advisory 1.45) | 47 | 9.6 ms | 46 |
  | pad wake-ups | 88 | 9.6 ms | 84 |
  | USBHOST and DSS wake-ups | 92 | 9.6 ms | 88 |
  | **`AUTO_OFF` (retention's setting instead)** | 24 | **198 ms** | **0** |
  | all four | 24 | 178 ms | 0 |

  Why the signal wakes the SoC is not known. It is not the missing TWL scripts: v58 has them and does the same.
- **So no current measured with that signal, v54's included, is that of a phone resting in OFF.**
- **Without the signal CORE OFF saves a little** (v55d with `off_skip` 4, no limit, 30 s per phase, same boot): 11.5 / 12.8 mA
  against 13.4 / 13.1 with only the DPLL3 stop, on average 1.1 mA less; the two pairs differ a lot (1.9 and 0.3)
  (`power-20261229-201013/`). 263 CORE OFF entries, no error. Most quiet samples in OFF are 10 mA, without OFF 13; peaks up to
  21 mA raise the average. VDD1 and VDD2 get only the retention voltage this way.
- **Current, v55, cable out, same boot, two phases each:** one CORE OFF per phase: 12.3 / 13.7 mA against 14.5 / 14.5 with only
  the DPLL3 stop, so the MPU OFF part no longer costs power (v54: 3 mA more) (`power-20261229-191158/`). No limit: 23.2 / 17.5
  against 14.8 / 14.6 (`-191603/`), with samples from 12 to 77 mA.
- **DPLL3 now stops with the MPU OFF:** 139 and 144 times in the phases with one CORE OFF, v54 3 and 6.
- **Not the cause of the extra current:** the I2C resume takes 0.03 ms at most after OFF (the wait is gone), the secure RAM save
  0.03 ms, sometimes about 7 ms.
- **No errors:** 1,721 CORE OFF entries on v55 and 678 on v55d, no wrong checksum, no failed secure RAM save, no reset.
- **The CPU keeps its rate over MPU OFF:** `CM_CLKSEL1_PLL_MPU`, `CM_CLKSEL2_PLL_MPU` and `CM_CLKEN_PLL_MPU` are the same before
  and after 17-21 entries at 300, 600 and 800 MHz (v55d, cable in, `offwake-20261229-194315/rate-off.txt`).
- Not tested on v55: wake-up by keys, RTC and USB from OFF, the modem link after OFF, 1 GHz.

### The patches


- **DPLL3 may stop in C6 too** (MPU OFF, CORE in retention). The TRM (SPRUGN4, 26.5) says that the ROM programs DPLL3 and
  the SDRC from the scratchpad after an MPU **and CORE** wake-up. It does not say what happens after MPU OFF alone, so
  the scratchpad is saved at the low rate before the WFI and again after it, as for CORE OFF. A sign that the ROM leaves
  at least the SDRC alone then: `SDRC_POWER` kept our 0x49 on v54 and did not get the scratchpad's value.
- **M2 goes back up only when DPLL3 is locked.** After MPU OFF nothing else waited for that.
- **I2C:** the hwmod code no longer waits for RESETDONE. The TRM says that bit is set only after I2C_EN, which the driver
  sets later. The reference port measured 14 ms with interrupts off at the first access to each bus after CORE OFF. The
  reset at boot still waits, in `omap_i2c_reset()`.
- **SSI:** the stale status after a context loss is cleared before the interrupts are enabled. The reference port got one
  word from the modem that was never sent after each OFF. Not covered: a loss while no interrupt was enabled.

After C6 the SRAM routine waits for the SDRC's DLL without a limit, and without the restart that the wake-up from retention
does first. It never hung in the runs above.

### How the drivers in CORE and PER come back after OFF

From the code of v55, not measured for each driver. CORE cannot go OFF while a functional clock in CORE, or one of McBSP2
to 4, is on (`omap3_core_clocks_off()`), so a driver that is active there keeps its registers. The notifiers
(`cpu_cluster_pm_*`) run whenever PER is to go OFF, which with OFF mode on is each time CORE is.

| Module | Restored by | Note |
|---|---|---|
| I2C1-3 | runtime resume, always | wait for RESETDONE removed in v55 |
| McSPI1-4 | runtime resume, always | |
| SSI | runtime resume, always | stale status fixed in v55 |
| UART2, UART3 | runtime resume, if `SCR` reads 0 | UART1 and UART4 are disabled |
| HSMMC2, HSMMC3 | runtime resume, if registers differ | |
| McBSP2, McBSP3 | nothing | the clock is on while a stream is open; each new stream writes all registers |
| SDMA | notifier | a running channel refuses OFF |
| GPMC (OneNAND) | notifier | |
| GPIO2-6 | notifier or runtime resume | outputs held by the pads, see v52 |
| GP timers in PER | notifier, if in use | |
| Temperature sensor | notifier | |
| Mailbox | nothing | not in use on the N9: a user would keep it active, and its interrupt enable would be lost |
| USB (musb) | runtime resume | CORE stays on while its interface clock runs |
| INTC, control module, CM, SMS, `SDRC_POWER` | `omap_sram_idle()` | pads by the hardware, SDRC and DPLLs by the ROM |

No driver in use needs another patch. The mailbox needs one before the DSP is used; the reference port has it (`df1eb9813`).

## v54, CORE and PER OFF in idle (2026-12-29)

**CORE OFF works in the rescue system, but it costs power for now.** Off by default: it needs `pm_debug/enable_off_mode`
at 1 and a number of entries in `pm_debug/core_off_budget`; both are 0 at boot. Rescue image (build `d420ac8fe9aadd82`),
eMMC unbound, SIM in, modem off. Debian has not run v54.

- **2,919 CORE OFF entries in one boot, all woke up:** no wrong checksum, no failed secure RAM save, no reset, no new
  kernel message. After the runs of `power-log.sh off`, M2, both refresh registers, `SDRC_POWER` and the CKE pads are the
  same as before. Budget 1, 10, 100 and no limit: `build/hw/power-20261229-174917/`, `-175346/`, `-175611/`, `-180128/`.
- **Current, no limit, 30 s per phase, same boot:** DPLL3 stop only 13.3 / 13.0 mA, CORE OFF 20.3 / 34.4 mA. The samples
  with OFF spread from 16 to 80 mA, so the averages are rough. The design asks for 3 mA less, not more.
- **Likely causes.** (1) With OFF on, idles that would stop DPLL3 in C5 go to C6 or C4 instead, and both keep DPLL3
  locked: `omap_sram_idle()` lets it stop only with the MPU not OFF, or with CORE OFF. With a single CORE OFF entry per
  phase, C6 had 198 of 351 idles and the phone already drew 3 mA more. Without a limit, C4 and C6 had 399 of 834 and 449
  of 975 idles. (2) After CORE OFF the first access to each I2C bus waits for a reset flag that the I2C sets only once it
  is enabled; the reference port measured 14 ms with interrupts off, and our `omap_hwmod_3xxx_data.c` has the same flag
  set. (3) Without Nokia's TWL scripts VDD1 and VDD2 are probably not lowered in OFF, but they are in retention. The
  counts are measured; how much each cause costs is not.
- **Not every try reached OFF:** the kernel used 896 of the budgeted tries and CORE's counter rose by 894. In the other
  two the wake-up came first, and the checksums stayed right.
- **Wake-up from OFF** by RTC alarm, volume up, volume down, power key and USB plug, one each, with CORE going OFF
  several times a second before each (`power-20261229-180852/`). *Later finding (2026-12-30): the `sys_nirq` pad had no
  wake-up bit, so the timer may have woken the SoC first; see the top of this file.* In the first try (`-180419/`) the first key press lit the
  console, and CORE cannot go OFF with the screen on.
- **Reboot after OFF:** back in NOLO, `pm_io` 1, normal boot (`v54-20261229-180915/`).
- With OFF disabled, `power-log.sh dpll3`: locked 19.0 / 18.8, stopping 16.3 / 16.2 mA, on average 0.8 mA above v52
  (`power-20261229-174527/`). **On the boot before, the same image drew 22.5 / 22.2 and 19.7 / 20.2 mA**
  (`power-20261229-174153/`). That one followed a power-off, the other a reboot; the cause is not known. Compare currents
  only within one boot.
- With the cable in CORE does not sleep, also with the gadget unbound: the interface clock of the USB controller stays on
  (`v54-cable-20261229-174550/`). SGX, CAM and IVA2 go OFF at once; DSS and USBHOST go OFF with the MPU and read ON while
  it runs.
- `SDRC_POWER` can read 0x49 instead of 0x09 after MPU OFF: the self-refresh bit that is set before each WFI is cleared
  only by the wake-up from retention.

## v53, MPU OFF in idle (2026-12-29)

Off by default: `echo 1 >/sys/kernel/debug/pm_debug/enable_off_mode` turns it on. Only MPU and NEON go OFF; CORE and PER
stay in retention. All runs in the rescue image (build `f59e2e1fb038f0f9`), eMMC unbound, one boot, SIM in, modem off. Logs
`build/hw/v53-20261229-172515/`, `v53-20261229-172645/` and `power-20261229-173040/`.

- **It works: 1607 MPU OFF entries, no wrong checksum, no reset, no new kernel message against v52.** CORE and PER OFF
  stayed at 0. Back at 0, the switch stops it at once.
- Cable in, 30 s: 457 entries. Cable in, two rounds of 300, 600 and 800 MHz with 4 s each: 48-60 entries at each rate,
  so OFF entries survive a change of rate. Whether DPLL1 then runs at the new rate was not read back. `cpufreq-dt.ko`
  has to be loaded in rescue for this.
- `power-log.sh mpuoff`, cable out, CPU held at 600 MHz: 826 entries, 15 checksums. Retention 19.5 and 20.2 mA, MPU OFF
  18.8 and 19.5 mA. That is 0.7 mA less in both pairs, but with 6 samples a phase and a spread of 0.5-1.4 mA it proves
  no saving. None was expected: DPLL3 stays locked in this state.
- Not tested: Debian with MPU OFF, wake-up by keys or touch, 1 GHz, and rate changes by the governor while idle.

## v52, groundwork for OFF mode (2026-12-29)

The kernel refuses OFF. Logs `build/hw/v52-20261229-165018/`, `power-20261229-165408/`, `v52-debian-20261229-165423/`,
`v52-storm-20261229-165758/` and `v52-storm-20261229-170047/`.

- Secure RAM saved once at boot, return 0, no failures. Writing 1 to `enable_off_mode` and 0 to
  `core_pwrdm/suspend` both fail with "Operation not supported". No new kernel warnings against v51.
- `power-log.sh dpll3`, cable out: locked 18.2, stopping 16.0, locked 17.5, stopping 15.5 mA, CORE retention 92-97 %,
  6 checksums, none wrong. v47 had 18.5 / 16.0 / 18.8 / 16.2. Measured on the first v52 build (`275071773b03ac8b`).
- **Interrupt storm at boot, found and fixed.** Booted after a sleep with the cable out, the first build took 300002-300004
  `pm_io` interrupts ("irq 121: nobody cared", 3 times) before PM init, seen twice; it cost 1.5 s in rescue. Without
  such a sleep it does not happen. The kernel enabled pad wake-ups long before it requested their interrupt. The fixed
  build (rescue `3411325bb80012f1`, Debian `9b23027f807646d3`) leaves them off until idle: 1 interrupt after the same
  sleep. Which pad it is, is not known: no wake-up event bit was set in the pad registers before the reboot.
- **Debian on the fixed build passes** (`build/hw/v52b-debian-20261229-171024/`, `keys-20261229-171253/`,
  `audio-20261229-171406/`, `modem-20261229-171214-probe/`): no failed units, touch in all corners and a swipe, volume
  keys 3/3 each, power key 2/2, two quiet tones clean by ear, Wi-Fi scan 5 networks, Bluetooth scan 2 devices, modem
  identified and off again (it saw no SIM). v50's modules in the NFS root are v52's: only the vibrator's file differs,
  with the same source version.
- Not tested: Wi-Fi association, a Bluetooth connection, vibration, and the fixed build's idle current (only boot code
  changed). The `pm_wkup` rate is only known from rescue, about 27 a second, below the limit of 100.

Small issues found by the review of v52, left alone:

- Suspend states are picked before the kernel knows whether CORE OFF is possible.
- `omap3_pm_idle()` calls `omap3_do_wfi()` from C, so switching the cpuidle governor can crash. A mainline bug.
- The N950 gets the pads' wake bits too, but not the N9's rule for them: it may see extra PRCM interrupts.
- `reboot-test.sh` takes any command line with `wait-nolo.sh` in it for a running waiter.
- Without the reserved secure RAM area the ROM is still called with a `kmalloc()` buffer.

Choices to know: GPIO outputs in a bank whose interface clock is off are not held over PER OFF, as reading such a bank
aborts. In suspend that was every bank (found by reading, before any OFF in suspend); v67 keeps their clocks on there. Pad wake-ups only in CORE idle are for the N9 alone, since other boards may use them for UARTs.

## Older notes

**Idle power: 19 mA dark with a SIM in and the modem off (v46a, 2026-12-24); the 35-36 mA below were without a SIM.** **35-36 mA dark on v36 (2026-12-20). Chips and unused domains ruled out since.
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
  **Done on v47 (2026-12-24), off by default** (`echo 1 >/sys/module/dpll3_idle/parameters/enable`, or `dpll3_idle.enable=1`). [Design](../superpowers/specs/2026-12-24-n9-dpll3-idle-design.md).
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
  **Do not write 1 to `pm_debug/enable_off_mode`** before v53, nor use a `ti,twl4030-power-idle*` compatible, yet:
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
