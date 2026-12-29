# Display

Moved from `docs/HANDOFF.md` on 2026-12-29, wording unchanged. Newest first, then the older investigation.

## Extras still open

Display extras, none blocking: TE (deferred by the owner), ULPS/low-power (with suspend),
then send 0005-0011 upstream. `scripts/display-test.sh` still runs the full display checks.

## Log

**2026-12-17 ~16:39–16:41 (hardware, v14 into Debian): the console display is done.** NFS root,
`running` with 0 failed units at 41 s (kernel 7.4 s + userspace 33.7 s), eMMC read-only, panel
up at 4.25 s, 0 WARNs/timeouts/ACK errors; `consoleblank=60` blanked it (`fb0/blank` = 1 at
67 s). The owner saw the console come up early. Journal errors: only known items, plus the
missing `/etc/default/locale` (below). Logs: `build/hw/v14-debian-20261217-163909/`. Powered off
with `systemctl poweroff` at 16:40:47 (~1.7 min on v14).

**2026-12-17 ~16:29–16:31 (hardware, v14-rescue): the display comes up at boot.** NOLO's
disclaimer was replaced by the console text and the boot logo (owner). `panel revision fe.91.96`
at 4.26 s, fbcon on fb0 (60x53) at 4.29 s, the DSI encoder bound by itself (`devices_deferred`
empty), 0 WARNs, 0 vblank/Framedone timeouts, 0 ACK errors through 50 s; backlight 255,
`bl_power` 0. `fb0/blank` reads 4 at boot: fbdev's initial value for drivers with an `fb_blank`
hook (`register_framebuffer()`), not updated by DRM's first modeset; harmless. The display test
was skipped (blank/unblank code unchanged since v13). Log: `build/hw/v14-rescue-20261217-163005/`.
Powered off (`poweroff -f`) after ~85 s.

**2026-12-17 ~16:20 (no hardware): v14 built, display built in** (`build/zImage-n9-v14`,
`build/zImage-n9-v14-rescue`; patches unchanged since v13). `n9.config`: `DRM`, `DRM_OMAP`,
`DRM_PANEL_DSI_CM` = y, `modprobe.blacklist=omapdrm` removed from `CONFIG_CMDLINE`. The DSI
encoder defers until the panel driver binds (`omapdss_device_init_output()` →
`drm_of_find_panel_or_bridge()`); built in, the deferred-probe retry at `late_initcall` should
bind it with no kick (confirmed on hardware, above). `/srv/n9-rootfs` now holds v14's modules (new
`scripts/build-rootfs.sh modules`: replaces only the modules; omapdrm/panel-dsi-cm are in
`modules.builtin`). `scripts/display-test.sh` now checks a built-in display instead of loading
it. The risk is v6's failure mode (a hang in the boot path, watchdog reset, no log): the
timeouts behind it are fixed, so the rescue image was booted first (it passed, above).

**2026-12-17 ~16:12 (hardware, v13-rescue): the bottom rows are black. The display is
complete for portrait use.** Load clean (`panel revision fe.91.96`, 0 WARNs, 0 vblank/Framedone
timeouts, 0 ACK errors, the partial-mode commands accepted). The owner saw the striped band
replaced by black. Unblank was not re-checked on v13 (it runs the same `dsicm_power_on()` as
the first enable). Logs: `build/hw/display-20261217-161257/`. Phone powered off.

**2026-12-17 ~16:10 (no hardware): v13 built** (`build/zImage-n9-v13`,
`build/zImage-n9-v13-rescue`). 0006 now puts the Pyrenees in DCS partial mode for rows 0–853
at every power-on (`SET_PARTIAL_ROWS` 0..853 + `ENTER_PARTIAL_MODE`, after the update window,
before display on, as the reference driver does), which should switch the striped bottom 10
rows off. 0006's message was wrong ("only the first 854 rows are visible behind the glass"):
the owner sees rows 854–863; fixed. Confirmed on hardware (above).

**2026-12-17 ~16:04–16:10 (hardware, v12-rescue): vblank fix confirmed.** 0 WARNs, 0 vblank
or Framedone timeouts, 0 DSI errors across load, 40 console lines (0.12 s in total, was >= 1 s
each), `fb0/blank` = 0 unblank (returned in 0.19 s; the v10 hang is gone), and colour bars
written to fb0 show red/green/blue/white top to bottom (correct). **New:** after unblank a strip
of about 1% at the bottom (portrait) is glitched: the panel's 10 hidden rows 854–863 showing
stale GRAM, since we never enter DCS partial mode (the reference driver does,
`partial_start`/`partial_rows`, `MIPI_DCS_SET_PARTIAL_ROWS` + `ENTER_PARTIAL_MODE`). Notes:
a tty write does not unblank a `consoleblank`ed console; unbinding fbcon is not needed for the
bars if the panel is unblanked right before. `poweroff -f` hung the SSH session (phone did
power off). Logs: `build/hw/display-20261217-160408/`. Phone powered off.

**2026-12-17 ~16:05 (no hardware): v12 built** (then booted, above) (`build/zImage-n9-v12`,
`build/zImage-n9-v12-rescue`). New **0011** fixes the 1 s vblank-wait WARN: the fbdev damage
worker (upstream `d8c4bddcd8bc`, 2025) waits for a vblank whenever `drm_crtc_vblank_get()`
succeeds, and `omap_irq_enable_vblank()` succeeded for the manually updated (command-mode) CRTC
too, whose LCD VSYNC interrupt never fires in stall mode. It now returns `-EINVAL` there (as the
core does for a CRTC without an `enable_vblank` hook), so `vblank_get` fails and nobody waits;
page-flip events still come from FRAMEDONE. Upstream `06c2b8d7ea2` (in rc7) fixed only the
fbdev-not-on-CRTC-0 case. The debug switch (old 0012) is dropped; the OneNAND LOCAL patch is
now 0012. `scripts/display-test.sh` is rewritten for the v12 session (see the next steps).

**2026-12-17 ~16:05 (hardware, v11-rescue): THE DISPLAY WORKS.** The owner saw the console text
and the red/green/blue blocks, in portrait (480x854, as expected: no rotation yet). Panel enable
clean (`panel revision fe.91.96`, no ACK errors), brightness 255, 0 Framedone timeouts.
`consoleblank=60` then blanked it through the real panel disable path (no "Skipping disable").
Remaining: the 1 s vblank-wait WARN on every fbcon update (with `dmesg -n 8` their traces
flood the console; leave the loglevel alone next time). Logs: `build/hw/display-20261217-155248/`. Phone powered off.

**2026-12-17 ~16:00 (hardware, v10-rescue): FRAMEDONE works.** The FIFO-threshold fix (0009) is
confirmed: every frame completes (~12–20 ms). The screen stayed black for two more reasons, both
fixed in **v11** (`build/zImage-n9-v11`, `-v11-rescue`, built, not booted): 0008's early first
frame broke the panel's enable, and the DSI backlight starts at brightness 0. See
[v10 results](#2026-12-17-v10-on-hardware-framedone-works-screen-black).

**2026-12-17 evening (no hardware):** the omapfb vs omapdrm comparison found one register
difference in the DISPC → DSI path: the OMAP3 DSI FIFO-bug thresholds, which omapdrm never
applies. Fixed in patch 0009, in **v10** (`build/zImage-n9-v10`, `build/zImage-n9-v10-rescue`,
built, not booted). See [the comparison](#2026-12-17-omapfb-vs-omapdrm-comparison-fifo-thresholds).

Last session: 2026-12-17 ~16:15–16:41: v14 built, then v14-rescue and v14 Debian on the phone
(display built in, both passed). Earlier on 2026-12-17: v9–v13 display sessions (sections
above and below). Before that: 2026-12-16, ended 23:16. Git repo, branch `main`.

**2026-12-17 afternoon (hardware):** v9 booted; FRAMEDONE still never arrives with any
`n9_cm_preframe` value (0–3), so suspects 2 and 3 are ruled out. The transfer is stuck between
DISPC and the DSI video port. See [v9 results](#2026-12-17-v9-on-hardware-all-preframe-values-fail).

**2026-12-17 (no hardware):** three causes for the FRAMEDONE timeouts found in the source, a fix
for the first and run-time switches for the other two in **v9** (`build/zImage-n9-v9`,
`build/zImage-n9-v9-rescue`, built, not booted), and `scripts/display-test.sh` runs the whole test
in one short session. The NFS root now has v9's modules (the stale-modules item below is done).
See [2026-12-17 findings](#2026-12-17-findings-off-the-phone).

**Phase 2 display: done for console use (v14)** (omapdrm + `panel-dsi-cm` `nokia,pyrenees`,
patches 0005–0011, built in): comes up at every boot (rescue and Debian), fbcon in portrait,
correct colours, no vblank WARN, blank and unblank work, the 10 extra rows switched off. Open
(not blockers): landscape for a UI (DRM rotation; the console is landscape from v15), TE,
the reference driver's ULPS/L3-hold/low-power handling (with suspend, Phase 3), upstreaming. History: [display status](#phase-2-display-panel-answers-frame-updates-fail-2026-12-16)
and the 2026-12-17 sections below it.
The last image that reached Debian is v14. `/srv/n9-rootfs` holds v14's modules (2026-12-17); after
each kernel rebuild run `scripts/build-rootfs.sh modules` before a Debian boot.

### Phase 2 display: panel answers, frame updates fail (2026-12-16)

The screen shows NOLO's "device modified" disclaimer for the whole mainline session (burn-in risk).
First step towards omapdrm + panel-dsi-cm:

- Patches 0005–0007 (before the LOCAL patches, now 0011–0012): dt-binding `nokia,pyrenees`; a
  `pyrenees_data` entry in DRM `panel-dsi-cm` (480x**854**, 48x87 mm, no TE yet); the N9 display
  in `omap3-n9.dts` (as the N950's, lanes `<2 3 4 5 0 1>` and the pyrenees compatible, both from
  the reference port, which drives the panel with a heavily patched omapfb instead).
  `dtbs_check`: only `ti,omap3-venc` has no schema, which the N950 shows too. `dt_binding_check`
  is clean. checkpatch: only the usual Signed-off-by and trailer-casing items.
- `n9.config`: `DRM`, `DRM_OMAP`, `DRM_PANEL_DSI_CM`, fbdev emulation and fbcon, all built in
  (the rescue initramfs has no modules). `consoleblank=60` in `CONFIG_CMDLINE`: the console
  turns the panel off after 60 s idle.
- **Hardware results (23:00–23:15):**
  - **v6** (all built in): the disclaimer blinked to black (panel reset), then no USB, then a
    reset into Harmattan. **v7** (display as modules, `modprobe.blacklist=omapdrm`, NFS root):
    also reset before Debian wrote its journal, probably udev loading v5's stale modules
    from the NFS root. Neither left a log (reset from 7.4 boots Harmattan, pstore lost).
  - **v8** = v7 without `n9.nfsroot=` (`build/zImage-n9-v8-rescue`, rescue only): stable. Modules
    copied in over SSH, `netconsole` to the host (`ncat -u -l -k 6666`; interface `usb0`),
    then `modprobe omapdrm` + `panel-dsi-cm` by hand. Log: `build/hw/10-netconsole-v8.log`.
  - The DSI encoder first sat in `devices_deferred` (no reason shown); writing it to
    `/sys/bus/platform/drivers_probe` bound it.
  - **The panel answers over DSI: `panel revision fe.91.96`** (stock's ID). Supplies, reset,
    lane order and LP commands are right.
  - **Frame updates fail:** a WARN in `drm_atomic_helper_commit_hw_done` at the first fbcon
    commit, then `vblank wait timed out`, `flip_done timed out` (10 s each) and
    `omapdss_dsi: Framedone not received for 250ms!` on every update. Built in, these
    10 s waits sit in the boot path, which is why v6 never reached userspace and the
    watchdog reset it.
  - Regulator cleanup at 34 s turns off the unused `vpll2` and `vmmc2` (DSI PHY, panel) while
    NOLO's picture is still up; the drivers enable them again at probe.
  - What the screen showed after the panel driver loaded was not noticed (owner). Watch it
    next time: black, garbage, a stripe, or still the disclaimer tells HS-side vs DISPC-side.
  - Debug state: `build/hw/10-v8-dss-debug.txt`. `poweroff` from rescue took ~20 s
    (stuck DRM work); `poweroff -f` finished it.
- **Next:** find why FRAMEDONE never arrives (HS mode or DISPC side; the N950 works upstream
  with the same driver, so compare its DSI clocks/config with ours, check whether
  `te_support`/TE or the 854-row frame matters, and check upstream for OMAP3 DSI command
  mode regressions). Keep the display modular and blacklisted until updates work.
#### 2026-12-17 findings (off the phone)

Code reading of v7.4-rc7 omapdrm against the reference port (`external/rm696_mainline_port`,
whose omapfb drives this panel), and the v8 log. Three suspects, all OMAP3 command-mode paths
that upstream probably hasn't run lately (Droid 4, the main DSI CM user, is OMAP4):

1. **The first frame's event is lost (bug confirmed from log + code; fix in patch 0008, upstream
   candidate, untested on hardware).** The v8 WARN is `drm_atomic_helper.c:2758`,
   `WARN_ON(new_crtc_state->event)` (checked). On OMAP3,
   `omap_atomic_commit_tail()` commits planes *before* the modeset enables (fc5cc9678e13, 2017,
   against sync losts). The CRTC isn't enabled yet at `omap_crtc_atomic_flush()`, so for a
   manually updated display no update starts and the event is never armed: that is the WARN in
   `drm_atomic_helper_commit_hw_done` (event not consumed) and then every `flip_done timed out`
   (10 s each). 0008 defers the flush + event to `omap_crtc_set_enabled()`. This explains the
   DRM-side timeouts, not necessarily the missing FRAMEDONE.
2. **Hypothesis: no NOP before each frame since `20207f78382`** (2026-08, "avoid sending bta sync all the time
   in writes", tested on video mode only). The update used to send DCS NOP + BTA on VC_CMD; now a
   BTA only. The old comment says updates stop working without something sent between frames.
3. **Hypothesis: no update window per frame.** omapfb's panel-dsi-cm sends DCS column/page address before
   every frame ("XXX no need to send this every frame, but dsi break if not done"); DRM
   panel-dsi-cm sends it once at enable.

Patch **0012 (LOCAL, debug; was 0010; dropped for v12)**: `omapdrm.n9_cm_preframe` (sysfs, read at every update): 0 = BTA
(mainline), bit 0 = NOP+BTA (pre-20207f78382), bit 1 = DCS window + BTA (omapfb), 3 = both.
Config: `OMAP2_DSS_DEBUGFS`, `OMAP2_DSS_COLLECT_IRQ_STATS`, `DYNAMIC_DEBUG` (the v8 dump had no
DSS registers). Set aside by reasoning, not measured (the debugfs dumps should confirm): lane order (the reference port drives pixels with the same
`<2 3 4 5 0 1>`), clocks (pck 24.6 MHz × 1.5 → ~221 MHz DDR on 2 lanes, as the reference's
221.76), and the GO bit (omapfb doesn't set it for manual updates either). Noticed in passing
(upstream, harmless with `te_support = false`): `dsi.c` and `panel-dsi-cm.c` look up GPIO
con_id `"te-gpios"`, i.e. property `te-gpios-gpios`, so the TE GPIO is never found.

**Blanking:** the DRM disable path already powers the panel down (display off, sleep in, then
`vpnl`/`vddi` off). `consoleblank=60` reaches it once commits aren't jammed by suspect 1, and
`display-test.sh` forces it with `fb0/blank` = 4. That's the stopgap; no extra code.

**Next session (~5 min of screen):** `scripts/boot.sh build/zImage-n9-v9-rescue`, then
`scripts/display-test.sh`. It asks what the screen shows at each step, and on any failure still
blanks and powers off. Results go to `build/hw/display-<time>/`. If FRAMEDONE still never comes
with any switch value, read `omapdss-*.txt`: DISPC_IRQSTATUS / DSI_IRQSTATUS / DSI_VC_CTRL(0),
and the DSI PLL/HS clock lines.

#### 2026-12-17: v9 on hardware, all preframe values fail

15:24, `build/zImage-n9-v9-rescue`, steps of `display-test.sh` run by hand over SSH (its `read`
prompts don't work from Claude's shell). Logs: `build/hw/display-20261217-152453/`
(`netconsole.log` is the full kernel log; `omapdss-3-pre{1,2,3}.txt` are register dumps).

- **No FRAMEDONE with `n9_cm_preframe` 0, 1, 2 or 3** (106 timeouts in all). Suspects 2 and 3
  are ruled out. Screen: a short flash of stripes/garbage at panel enable (most likely the panel's
  uninitialised GRAM, not our pixels), then black; nothing visibly changed in the preframe phases
  (owner, not sure). The notification LED blinked.
- **The transfer is stuck in hardware, and nothing reports an error:** `DSI_VC_TE(0)` =
  `8012c56b` (TE_START still set; TE_SIZE 0x12c56b = 1229760 bytes + 427 DCS bytes, i.e.
  2 lines per packet, as programmed), `DISPC_CONTROL` = `00018b09` (LCDENABLE still 1 in stall
  mode: DISPC never finished its frame), DSI IRQ stats: VC0 0 interrupts, no HS_TX_TIMEOUT,
  FIFO, sync-lost or CIO errors; VC1 (LP commands) works. So pixels most likely never move from
  DISPC into the DSI video port, and once wedged every later update fails.
- **Clocks were measured, and they match the reference:** DISPC fclk/lck 147.84 MHz,
  **pck 49.28 MHz** (div 3; the earlier "24.6 MHz" was the panel mode clock, not pck; the
  reference also ran 49.28 MHz before it moved to 36.96 MHz for Xv), DDR 221.76 MHz, TxByteClkHS
  55.44 MHz, LP 9.24 MHz. Other registers: `DSI_CTRL` 0108609f, `DSI_VC_CTRL(0)` 20810383,
  `DISPC_CONFIG` 00010204, `DISPC_DIVISOR` 00010003, `DSS_CONTROL` 0000001b.
- **Side effect of 0008 (needs fixing before upstream):** the first frame now starts at CRTC
  enable (28.41 s), *before* the panel driver has initialised the panel (revision read 28.85 s);
  afterwards `Failed to set dsi_if_enable to 0`. Not the root cause (v8, without 0008, failed
  the same way), but the first update must wait for the bridge/panel enable.
- **Crash:** reading omapdss debugfs (`dsi1_clks`, `dsi_dump_dsi_clocks` → `dsi_runtime_get`)
  after `fb0/blank` = 4 took a data abort in `_wait_softreset_complete` (DSI hwmod enable) and
  reset the phone (it came up as `0421:0106`, then powered off). The blank itself hung > 30 s,
  so whether the panel really went dark is unconfirmed. Don't dump debugfs after blanking.
- `boot.sh` bug: started while Harmattan was up in mass-storage mode (`0421:0518`), 0xFFFF tried
  `/dev/sda` (permission denied, nothing written), exited 0, and the script printed "Booted".
  Power the phone off before starting the waiter; `boot.sh` should check the exit/USB state.

**Next (off the phone):** compare register by register how omapfb (reference port, works with
this panel) and omapdrm program the DISPC → DSI video-port path for command mode: `DSI_CTRL`
(VP polarities, data width, line buffer, VP_CLK_RATIO), `DSI_VC_CTRL(0)`, `DISPC_CONFIG`/
`CONTROL` stall mode and the GO/enable order, `DISPC_SIZE_LCD`, `DSI_TIMING*`. A dump from a
working system would settle it: stock Harmattan via `/dev/mem` (needs root with CAP_SYS_RAWIO,
which `devel-su` may lack) or the 6.18 reference kernel's omapfb (RAM boot it, dump
`/sys/kernel/debug/omapdss`).

#### 2026-12-17: omapfb vs omapdrm comparison, FIFO thresholds

Code comparison of the reference port's omapfb (`external/linux_mainline_rm696`) with omapdrm
(v7.4-rc7), against the v9 dumps. **The same in both:** `DSI_CTRL` (every field, incl. VP bus
width 24, VP_CLK_RATIO, TRIGGER_RESET_MODE, EOT, DCS_CMD_ENABLE in DSI_CTRL on OMAP3), VC init and
VC_VIDEO = VP source + HS, TE_SIZE/long-header computation, stall mode + FIFO handcheck, load
mode, IO pad mode, GPOUT, TFT data lines, CM timings (hsw/hfp/hbp/vsw 1, so `DISPC_TIMING_H/V` = 0
is right), and the enable order (manager not enabled at enable, `dispc_mgr_enable` per update,
no GO bit). Re-applying timings and the VC source per frame (omapfb does) changes no register.

**The difference:** `dispc_ovl_compute_fifo_thresholds()` has a branch for
`FEAT_OMAP3_DSI_FIFO_BUG` (OMAP34xx/36xx) manual updates, but omapdrm only calls it from
`dispc_init_fifos()` with `manual_update = false`. omapfb's `apply.c` passes
`ovl_manual_update()` (= stall mode). The v9 dump has GFX `FIFO_THRESHOLD` = `03ff03c0`
(high 1023, low 960); omapfb would write `03c00380` (high 960, low 896: unit 1 byte, burst
64 bytes, FIFO 1024). **Hypothesis:** this is why DISPC never finishes a frame. Not confirmed
until it runs.

**Patch 0009** (upstream candidate, untested): `dispc_mgr_set_lcd_config()` recomputes every
overlay's thresholds from `config->stallmode` on FIFO-bug SoCs. The DSI encoder calls it before
the manager is enabled, so the first frame (0008) already gets them. Thresholds are in the saved
context; a full DISPC context loss re-runs the initial config (defaults) but also loses stall
mode itself, an existing limitation. For upstream: it sets all overlays, including any routed
to VENC; maybe restrict to overlays on the stall-mode channel.

**Next session (~5 min of screen):** power the phone off first, `scripts/boot.sh
build/zImage-n9-v10-rescue`, then the `display-test.sh` steps (it copies `build/modules`, which
are v10's). First check: `DISPC_OVL_FIFO_THRESHOLD(GFX)` = `03c00380` in the dump, then whether
FRAMEDONE arrives with `n9_cm_preframe` = 0. Don't read omapdss debugfs after blanking. If it
works, fix 0008's early first frame and drop 0011. `/srv/n9-rootfs` still has v9's modules.

Noted, not understood: `DSI_TX_FIFO_VC_EMPTINESS` = `00001f00` (VC0 field 0, VC1 0x1f) while
VC0's `TX_FIFO_NOT_EMPTY` (VC_CTRL bit 20) is 0. Check the TRM meaning if v10 still fails.

#### 2026-12-17: v10 on hardware, FRAMEDONE works, screen black

~15:58, `build/zImage-n9-v10-rescue`, steps run by hand. Logs: `build/hw/display-20261217-154442/`.

- **0009 confirmed:** GFX `FIFO_THRESHOLD` = `03c00380`; `DISPC_CONTROL` = `00018b08` (LCDENABLE
  cleared by hardware), `DSI_VC_TE(0)` = 0, "Framedone received!" for every update, 0 timeouts.
- **Screen black, no glitches (owner).** Two causes in the log:
  1. **0008's first frame broke the panel enable.** 0008 started the deferred first frame in
     `omap_crtc_set_enabled()`, but the bridge chain enables the panel *after* the CRTC. The frame
     (an async work item) was on the link when the panel read its ID: `ACK with ERROR (0x2): SoT
     Sync Error`, `dsi_vc_dcs_read(vc 1, cmd 0xda) failed`, `enable failed (-5)`. The panel
     stayed asleep/display off; later the blank logged "Skipping disable of already disabled
     panel". (In v8/v9 no frame moved, so the ID read worked.) **Fixed in 0008:** the deferred
     flush now runs from `omap_atomic_commit_tail()` after `drm_atomic_helper_commit_modeset_enables()`
     (`omap_crtc_flush_deferred()`).
  2. **DSI backlight at 0.** `panel-dsi-cm` registers its DCS backlight with zeroed `props`, so
     brightness starts at 0 and `backlight_enable()` writes 0 (the Droid 4 uses an external
     backlight, so it never showed). The reference driver starts at 255. **New patch 0010** sets
     `props.brightness = 255`. Setting 255 by hand in v10 changed nothing, as the panel was off.
- **Other issues seen:**
  - Each fbcon damage update waits for a vblank and times out after 1 s with a WARN
    (`drm_crtc_wait_one_vblank` from `drm_client_modeset_wait_for_vblank`): a manually updated
    CRTC has no vblank. Next bug to fix (probably report no vblank for manually updated CRTCs).
  - Unblanking (`fb0/blank` = 0) at 81 s re-enabled DSI, then hung; fb0 still read blank = 1.
    After that the kernel sent frames back to back (~12 ms each). With dynamic debug on (`dsi.c`
    `+p`) the log flood over netconsole stalled SSH (banner timeout); telnet still worked.
    **Don't enable dsi.c dynamic debug next time** (or only briefly).
  - The phone was powered off over telnet with `poweroff -f`.

**Next session:** boot `build/zImage-n9-v11-rescue`, load the modules **without** dynamic debug,
check the panel enable has no error, brightness reads 255, and ask what the screen shows. Then
fix the vblank wait, and blank + poweroff.

- Not done yet: the 10 hidden rows (the reference uses DCS partial mode; check whether rows
  854–863 show), TE, rotation to landscape, backlight/brightness behaviour, and the
  reference's ULPS, L3-hold and low-power-mode handling.
