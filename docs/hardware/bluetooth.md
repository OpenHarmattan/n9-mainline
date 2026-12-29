# Bluetooth

Moved from `docs/HANDOFF.md` on 2026-12-29, wording unchanged.

## Summary

**Bluetooth Stage 2: done (2026-12-19, kernel v26).** Plan
`docs/superpowers/plans/2026-12-18-n9-bluetooth-stage2.md`, 8 hardware sessions on 2026-12-18.
Stage 3 (power) is **deferred to the suspend phase** (owner, 2026-12-18).

| Area | Result | Patches / where |
|---|---|---|
| Automatic recovery from a wedged chip | 1 reset per wedge, `hci0` back in ~1-3 s, bonds kept; a dead chip ends with `hci0` down, no loop | 0029 (sessions 1, 2) |
| Wedge during pure ACL (A2DP) | detected in ~5 s by a check command, then reset | 0031 (sessions 3, 4, 7) |
| Unload while wedged | <1 s (was 30.8 s: flow control off on close) | 0028 (session 1) |
| LE `pair` on a link still being set up (Finding 1) | kernel bug in MGMT `pair_device()`, fixed; bonds | 0030 (session 2) |
| BLE-only clicker (HoG) | bonds, keys, reconnects by itself | session 2 |
| Stress | inquiry 95/100, power 12/12, OBEX 20 MB both ways, A2DP 10 min | session 2 |
| UART line errors under RX | cause: RTS dropped while the chip wakes the host (runtime-PM race); 0 errors under load since the fix, RTS changes per 5 MB push 14 600 -> 10-14 | 0032, 0033 (sessions 5-7) |
| OBEX-push kernel crash (SDMA in-band error -> L3 `BUG_ON`) | 2 in ~39 pushes on v25, 0 in 60 on v26; cause not understood | watch with `v26-dbg` |
| SCO over HCI | possible (TI 0xFE10); not tested | Later phases, Phase 3 |
| Upstream | `kernel/upstream/bluetooth/` (cover + 10) and `kernel/upstream/serial/` (1), not sent | Task 6 |
| Whole-branch review | 3 Important + 2 regraded, fixed in v27 (not booted): stuck recovery flag, stale RX frame, `ti1273.bin` fallback, user channel guards, cover letter wording; 7 minors deferred (Next steps 1) | v27 |

Stage 2 rulings worth keeping (from the ledger `.superpowers/sdd/2026-12-18-n9-bluetooth-stage2/`, deleted
after the merge on 2026-12-19):
- **0031's design**: not a drain-timeout reset (with CTS held the kfifo fills and `nokia_dequeue()` is never
  called again) and not a plain silence timer (a peer that went away keeps a link silent up to its supervision
  timeout, 40.9 s; a reset then drops every other link). Instead: data queued and nothing received for 3 s ->
  HCI Read Local Version; a stuck chip lets it time out and 0029 resets.
- **RX resync**: fixed at the cause (0032/0033, the RTS race), not with a resync patch. If a desync from
  another cause shows up, only ERTM and 0029 recover it.
- **0029's stale frame** is dropped with a flag (`NOKIA_RX_RESYNC`, set in `nokia_reset()`, consumed in
  `nokia_recv()`), not a free in `nokia_reset()`: `nokia_recv()` runs from the tty flip-buffer work with no
  lock shared with setup. Bytes still in the flip buffer after the flag clears can start one garbage frame.
- **Not patched, not seen**: finishing TX before power-off (no PM usage-count warning in any log); ignoring
  serdev breaks (the breaks were real RX loss from the RTS race, 0 since 0032).
- **Series order**: core first (hci_sync, MGMT), then hci_nokia in its tested order; the cover letter groups by
  theme. Reordering would ship hand-rewritten patches no hardware ran (0033 edits 0028's `nokia_dequeue()`).
- **Mail headers**: real `To:`/`Cc:` from get_maintainer only (no git-fallback authors; the tree's history is
  shallow), plus linux-omap on the serial patch; serial is one patch without a cover letter.
- **The OBEX/SDMA crash** is not raised in the series: it is not in the series' code, 0 in 60 pushes on v26.
- No failing-test-first step for any hci_nokia change: there is no host harness; the tests are the hardware
  sessions.

**Bluetooth Stage 1: done (2026-12-18, kernel v21).** Stock trixie BlueZ 5.82 + PipeWire on
our kernel; the WL1273 (ver_id 0xd1, LE firmware) runs at mainline's 3.69 Mbaud with UART2 DMA on.

| Area | Result | Patches / where |
|---|---|---|
| Bring-up: firmware by chip version, LE states quirk | adapter up, scans, pairs | 0023, 0024 (core), 0025 |
| Receive errors under runtime PM | fe/pe/brk 0 through every session since v20 | 0026 (8250_omap), 0027 |
| Unload on a wedged chip | no D-state hang; checked in code, not yet on a wedged chip | 0028 |
| Power cycles, rfkill, re-probe, missing firmware file | pass (Review Focus 1, 2, 4, 5) | Task 4 |
| Bond, RFCOMM, OBEX both ways (3 MB, sha256 ok), PAN, GATT read, LE connect | pass with the host peer | Task 5 session A |
| Classic HID keyboard, LE HID keyboard (HoG), A2DP to a speaker (clean), HFP signalling | pass with the owner's devices | Task 5 session B |
| Rootfs: firmware, BlueZ, PipeWire, user `n9`, obexd drop-in | in `scripts/build-rootfs.sh` and the overlay | Tasks 1, 5 |

Open from Stage 1 (none blocking): the chip **wedged twice on v20** (after LE activity to the
dual-mode PC, then a BR/EDR Create Connection timed out and RX went silent) and never on v21, so its
trigger and 0028's recovery path are unseen on hardware; LE `pair` fails when the link is still being set up (Finding 1 below, workaround `connect`;
cause found in Stage 2 Task 3, fixed in v24 by 0030); MOMENTUM 4 headphones
refused pairing; no Bluetooth mouse tested. Not needed after all: UART2 without DMA and a separate
3.69 Mbaud opt-in (mainline already runs at 3.69 Mbaud; A2DP and 3 MB OBEX were clean). Upstream:
0023-0028 not sent (the owner adds `Signed-off-by`).

## Open items and work log

**Bluetooth: Stages 1 and 2 done** (branch `n9-bluetooth`). Left, in order:
- ~~finish the v27 check~~: done 2026-12-19 (session 9, all tests pass; 0023/0029 "Tested on" and the
  cover letter updated, `kernel/upstream/` rebuilt, `check-task6.sh` exit 0). The phone is off.
- ~~merge `n9-bluetooth` into `main`~~: done 2026-12-19 (fast-forward, owner's go-ahead). Stage 2 ledger
  and the `build/upstream-wt` worktree deleted; branches `upstream-bt` / `upstream-serial` in
  `external/linux` kept until the series is sent.
- deferred review minors (none blocking; fix before sending or note them):
  - rfkill set during a recovery is not honoured;
  - a Hardware Error during a failed first power-on leaves the index unannounced;
  - the hci_sync comment overstates the quirk (`is_advertising_allowed()` still reads
    `le_states`), it warns on every power-on, and it also swallows -ETIMEDOUT;
  - `omap8250_restore_regs()` keeps the old MCR-before-EFR order (moot on the N9: UART2 never
    suspends while open);
  - powering off a wedged adapter powers it back on after the recovery;
  - pre-existing runtime-PM refs held across an unbind while host-wakeup is high;
  - a failed recovery needs `hciconfig hci0 up` (now stated in the cover letter);
- **the whole-branch review**: done 2026-12-19 (fixes in v27, on hardware in session 9);
- **Upstreaming deferred (owner, 2026-12-19): nothing is sent until everything on the N9 works.**
  The series stays in `kernel/upstream/` (rebuild with `sh scripts/upstream-series.sh`). When the
  owner calls it, before sending (all of it, plus 0001-0004 in item 7, in one upstream phase):
  - rebase onto `bluetooth-next` / `tty-next` (not a Linus tag) and re-test on the phone;
  - fix three of the review minors above (hci_sync comment, rfkill during recovery, power-off of a
    wedged adapter powers it back on); list the rest in the cover letter;
  - `Fixes:` tags for patch 2 (MGMT race) and the serial patch;
  - BlueZ `mgmt-tester` in a VM for patch 2 (it changes every LE pairing);
  - AI disclosure per `Documentation/process/generated-content.rst` (cover letter + a line per
    changelog). **No Co-authored-by / Co-developed-by** (needs a Signed-off-by an AI can't give;
    `coding-assistants.rst`: AI must not add Signed-off-by). The owner adds their own
    `Signed-off-by` and must be able to defend every line: walk them through each patch first;
  - credit zsavajji in the changelogs of the patches based on their findings;
  - send with `b4` (`b4 send --web-auth`, no SMTP needed; `--reflect` dry run first):
    `kernel/upstream/bluetooth/` to linux-bluetooth (To/Cc in the headers), `kernel/upstream/serial/`
    to linux-serial (Greg KH, Jiri Slaby; Cc linux-omap, linux-kernel);
- keep booting the debug image (**`v27-dbg`** now; `scripts/build-dbg.sh` names it by `TAG`, default
  v27) with the crash catcher in Bluetooth sessions (item (a) below);
- then **Wi-Fi** (item 1a: design and plan written 2026-12-19).
History of the Bluetooth work, oldest first (design
`docs/superpowers/specs/2026-12-17-n9-bluetooth-design.md`, plan
`docs/superpowers/plans/2026-12-17-n9-bluetooth.md`, executed **inline**
(superpowers:executing-plans). Ledger with every ruling:
`.superpowers/sdd/2026-12-17-n9-bluetooth/progress.md` (gitignored; read it first: Tasks 1-4
have `complete` lines, plus the RX-fix entry and its v20 hardware plan; resume with that plan, then Task 5). Stage 1 = v18:
- **Done, Task 1** (`2ecf020`): `scripts/build-rootfs.sh firmware` (installed in
  `/srv/n9-rootfs`), packages, user `n9`, `/etc/locale.conf`, WirePlumber no-seat conf,
  `scripts/bt-test.sh`. Also fixed: rootfs tarballs packed every file as root:root (cp -a of the
  overlay chowned the rootfs root to the host user).
- **Done, Task 2** (`d2181cf`, hardware 22:16-22:23): live root updated, PipeWire/WirePlumber
  active as `n9`; **ver_id 0xd1**; plain file = HCI Reset timeout, LE file = LE states short.
  See the 22:16 entry in Current state.
- **Done, Task 3** (`7696b78`): patches **0023** (firmware by chip version + MODULE_FIRMWARE
  for all four files) and **0024** (`HCI_QUIRK_BROKEN_LE_STATES` with the LE firmware);
  LOCAL OneNAND is now **0025**; `CONFIG_UHID=m`. Build, `W=1`, check-config clean; checkpatch
  only the missing Signed-off-by. Images `build/zImage-n9-v18`, `-v18-rescue`; v18 modules
  already installed in `/srv/n9-rootfs`. **Not booted yet.**
- **Done, Task 4** (hardware 22:44-22:58, see Current state): v19 (core patch 0024), adapter
  up, paired with the PC, Review Focus 1, 2, 4 passed with runtime PM held on.
- **Done, RX fix: v20** (hardware 23:04-23:08, see Current state; Stage 2 rows pulled forward): 0026 `serial: 8250_omap:
  Raise RTS only after enabling autoRTS` (the MCR write came before the LCR 0xbf / EFR access,
  so the chip's first characters met parity + 2 stop bits), 0027 `Bluetooth: hci_nokia:
  Toggle only RTS on runtime suspend and resume`; LOCAL = 0028. (The spec's "autoRTS only if
  RTS rose after flow control" row is already fixed in 7.4: `restore_regs` re-applies mctrl
  last.) Images `build/zImage-n9-v20`, `-v20-rescue`; modules in `/srv/n9-rootfs`.
- **Task 5 session A partly done** on v20 (see the 23:12 entry in Current state).
- **Done, wedge-unload fix: v21** (2026-12-18, off the phone, **not booted yet**): patch
  **0028** `Bluetooth: hci_nokia: Bound the wait for the UART to drain`: `nokia_dequeue()`
  waits at most 1 s (`NOKIA_TX_DRAIN_TIMEOUT`) instead of forever, and `nokia_close()` flushes
  the UART TX buffer (else `serdev_device_close()` waits the port's 30 s `closing_wait` on a
  chip that never raises CTS). LOCAL = **0029**. Build, `W=1`, checkpatch (only Signed-off-by)
  clean. Images `build/zImage-n9-v21`, `-v21-rescue`; modules in `/srv/n9-rootfs`. The commit
  has no "Tested on" line yet: add it after the hardware check. Hardware check: if the chip
  wedges, `modprobe -r hci_nokia` returns within seconds (no D state) and the re-probe brings
  `hci0` back. Automatic recovery (`HCI_QUIRK_NON_PERSISTENT_SETUP`
  + `hdev->reset` on command timeout) goes into the Stage 2 plan.
- **Done, session A on v21** (2026-12-18, see Current state): GATT read, OBEX phone->host,
  PAN pass; HoG not done (harness); no wedge.
- **Done, session B on v21** (2026-12-18, see Current state): classic HID, LE HID (HoG),
  A2DP (speaker), HFP signalling pass, 0 errors, no wedge. Open from Task 5 (none blocking):
  MOMENTUM 4 A2DP (headphones refused pairing; retry with the owner's other devices' Bluetooth
  off), a Bluetooth mouse, Finding 1 (LE `pair` vs Security Request) for upstream.
- **Done, Task 6** (2026-12-18): Stage 1 summary in Current state; Stage 2 re-planned with
  the owner in `docs/superpowers/plans/2026-12-18-n9-bluetooth-stage2.md`. Scope: automatic
  wedge recovery (`hdev->reset` -> `hci_reset_dev()`, `hw_error` sets `HCI_SETUP`, the
  `btnxpuart` pattern), Finding 1, a stress run, the owner's BLE-only clicker,
  reference-port fixes only where a log shows the symptom, and an upstream series (not sent).
  Stage 3 (power) deferred to the suspend phase (owner). **Next: the owner reviews that plan,
  then its Task 1 (kernel v22).** Same branch `n9-bluetooth`; whole-branch review at the end
  of Stage 2. Stage 2 inputs from Task 5: automatic wedge recovery (`HCI_QUIRK_NON_PERSISTENT_SETUP`
  + `hdev->reset`), Finding 1, 0028's wedge path still to see on hardware, A2DP already clean at
  3.69 Mbaud (so the "UART2 without DMA" row may not be needed).
- **Stage 2 approved by the owner (2026-12-18); Task 1 done:** kernel v22 = v21 + **0029**
  `Bluetooth: hci_nokia: Recover from a controller that stopped answering` (`hdev->reset` ->
  `hci_reset_dev()`; `hdev->hw_error` sets `HCI_SETUP`; `nokia_setup()` clears it only after a
  recovery; no reset while `HCI_INIT` or a recovery is pending). LOCAL = **0030**.
- **Done, Task 2** (hardware session 1, see Current state): recovery passes; 0028 fixed (flow
  control off in `nokia_close()`) -> **kernel v23** (`build/zImage-n9-v23`, `-v23-rescue`; modules in
  `/srv/n9-rootfs`); "Tested on" lines in 0028 and 0029. **Next: Task 3** (off the phone): read
  `pair_device()` / `hci_conn_security()` / `smp_conn_security()` against the failing run (an LE
  connection already in progress when Pair Device arrives) and the btmon MGMT trace; fix in the
  kernel (kernel **v24**, patch 0030, LOCAL 0031) or write it up for BlueZ. Then Task 4 (session 2:
  clicker, Finding 1 check, stress; boot the newest image). Ledger:
  `.superpowers/sdd/2026-12-18-n9-bluetooth-stage2/progress.md`.
- **Done, Task 3** (off the phone): **Finding 1 is a kernel bug**. btmon (17:46:15): bluetoothd's
  auto-connect (Add Device) made the LE link; Pair Device came 43 ms after LE Connection Complete,
  while LE Read Remote Used Features was still pending, so the hcon was in `BT_CONFIG` and
  `hci_connect_cfm()` had not created the L2CAP conn yet. `pair_device()` accepts `BT_CONFIG` (a
  BR/EDR rule) -> `smp_conn_security()` saw `l2cap_data == NULL` -> `return 1` -> Pair Device
  answered **Success after 2 ms**, nothing paired. Then L2CAP started SMP by itself, the User
  Confirmation Request met bluetoothd with no bonding in flight (no agent) -> negative reply ->
  Auth Failed 0x05. Not fixed in bluetooth-next (`pair_device()` identical). Fix, patch **0030**
  `Bluetooth: MGMT: Pair an LE link only once L2CAP is set up`: `pair_device()` calls
  `hci_conn_security()` at once only for `BT_CONNECTED` or a BR/EDR link in `BT_CONFIG`; a new LE
  `connect_cfm_cb` (`le_pairing_connect_cb`) calls it after L2CAP is up (central: SMP already
  running, a no-op; peripheral: sends the Security Request; sufficient: completes). Build, `W=1`,
  checkpatch (only Signed-off-by) clean. **Kernel v24** (`build/zImage-n9-v24`, `-v24-rescue`);
  modules in `/srv/n9-rootfs`. Regression check the owner can run on a host: BlueZ `mgmt-tester`
  "Pair Device - LE *" (they cover the fresh-link path; none covers this race). The other
  Auth Failed lines in that btmon capture are a different device (an LE MIDI device's own
  no-bonding pairing, no agent), not this bug. **Next: Task 4** (session 2 on v24): clicker,
  Finding 1 check (reproduce the race: `remove`, then `connect` / let auto-connect start, then
  `pair` at once; expect Pair Device to wait for SMP and bond), stress. Then add a "Tested on"
  line to 0030.
- **Done, Task 4** (hardware session 2 on v24, see Current state): clicker pass, Finding 1 fix
  confirmed, stress pass (inquiry 95/100, power 12/12, OBEX 20 MB both ways, A2DP 10 min), a natural
  wedge recovered by 0029. The owner then ruled on two findings ("do both", see Task 5 below), then Task 5 (reference-port
  rows: the line-error row is now "seen"): (a) **a wedge during pure A2DP/ACL is never detected**
  (Review Focus 4 fails; candidate: 0028's TX-drain timeout calls `hci_reset_dev()`; not taken, see Task 5 below);
  (b) **UART fe/pe under sustained RX** at 3.69 Mbaud (payload intact; check whether LE links being
  up matters, and the reference port's RX handling). "Tested on" in 0030: done (v25). `scripts/bt-stress.sh` power mode should time the
  kernel side, not two `bluetoothctl` starts.
- **Task 5 started (owner: "do both"), v25 built, not booted.** (a) Patch **0031**
  `Bluetooth: hci_nokia: Check a silent controller with a command`: the handoff's candidate (0028's
  drain timeout) would not fire: with CTS held the UART buffer fills, `hci_serdev` parks the skb in
  `hu->tx_skb` and never calls `dequeue` again; and a reset on silence alone would drop every link
  whenever a peer goes away (supervision timeout up to 40.9 s). Instead: each packet handed to the
  UART arms a 3 s delayed work (oldest deadline kept), any received byte cancels it; on expiry it
  queues HCI Read Local Version through `hci_cmd_sync_queue_once()`. A live chip answers at once; a
  stuck one lets it time out (2 s) and 0029 resets it: detection ~5 s. LOCAL = **0032**. (b) Reading:
  8250_omap's DMA IRQ path passes the LSR read at IRQ entry to `serial8250_rx_chars()` after the RX
  DMA flush, so error bits may belong to bytes DMA already took (fits "payload intact"); the reference
  port ran UART2 without DMA. Experiment image `build/zImage-n9-v25-nodma` (v25 zImage +
  `build/omap3-n9-nodma.dtb`, `dmas`/`dma-names` removed from `serial@4806c000`; not committed).
- **Done, hardware session 3 on v25** (2026-12-18, see Current state): Review Focus 4 passes (0031
  detects a wedge during A2DP, ~5 s); fe/pe counted with and without DMA, only with an LE link up;
  **one kernel crash during an OBEX push, not reproduced, log lost**.
- **Done, hardware session 4** (2026-12-18, see Current state): v25-nodma A2DP clean by ear; the crash
  not reproduced on v25-dbg (9 pushes, detectors silent); 0031 "Tested on" added (tree identical).
- **Done, fe/pe/brk analysis off the phone (2026-12-18 ~22:30)**; copies of the poll logs, snoops and
  journals in `build/hw/root-copy/` (gitignored). Results:
  - **Baud is exact on both ends:** host 48 MHz/13 = 3 692 307; the LE firmware's last command
    `0xff36` (TI Update UART HCI Baudrate) sets the chip to 0x00385713 = 3 692 307. Not a divisor problem.
  - **Not LE events:** only 1 of 9 session-4 error windows has any LE HCI traffic; the rest is
    plain BR-ACL OBEX RX. "Only with an LE link up" (session 3) rests on 2 clean no-LE pushes at
    ~0.8 errors/push: not evidence either way.
  - **Not runtime-PM edges** at the poll's resolution (~1.2 s, not 0.5 s: CPU busy): 4/12 error
    intervals had a PM status change vs ~30 % of all busy intervals.
  - **The errors are real data loss, hidden by ERTM.** Each error tick lines up with an L2CAP ERTM
    **SREJ** from the phone (DMA boot: 7 of 8 ticks, in the same poll window; no-DMA: both ticks at 20:18:46.18 and 20:20:31.16).
    The OBEX push runs over L2CAP ERTM (FCS + retransmission), so sha256 always matched. With PIO
    the bad byte desyncs H4 (`Frame reassembly failed` x15 at 20:18:46, `brk` tick); with DMA the
    flags are lost (serdev ignores them), the byte stays in the frame, ERTM's FCS drops it (one
    reassembly failure at 20:32:12). Rate ~1 per 6 MB of RX. **Basic-mode channels (A2DP media,
    RFCOMM payload, HID) have no such cover**: a glitch or silent corruption there.
- **Done, hardware session 5: the line errors come from runtime PM** (see Current state): 16 x 5 MB
  pushes alternating `serial0-0/power/control` `on`/`auto`: **`on` 0 line errors in 8, `auto` 7 in 8**
  (1 in 128 by chance). Two of the `auto` errors reached the stack (`ACL packet for unknown connection
  handle 192`; 13 x `Frame reassembly failed`).
- **Reading done (2026-12-18 ~22:05, off the phone), hypothesis H1 (confirmed in session 6, H1b):** with
  autoRTS on, the OMAP UART ignores MCR RTS (8250_omap: "autoRTS is enabled when RTS is raised";
  Harmattan's `hci_h4p` keeps MCR RTS = 0 in operation and toggles only `EFR_RTS`). So the RTS pin
  changes at the EFR write, which is only reachable with LCR = 0xbf (parity on, stick parity 0,
  2 stop bits): **every RTS change, up or down, happens inside a frame-format window**. 0026 only
  shortened the up window to one write. The up path is safe (the chip waits for RTS). The **down
  path in runtime suspend is not**, if the chip is still sending then: (H1a) it lowered host-wakeup
  before its last bytes were on the wire, or (H1b) it raised host-wakeup again and started sending
  (RTS still up) while the suspend callback was already running. A byte whose parity/stop slot meets
  the window gets pe/fe (pe x4, fe, brk in session 5 fit LCR 0xbf). Harmattan (`hci_h4p` from
  nemomobile/kernel-adaptation-n950-n9, `core.c`) clears `EFR_RTS` only when `LSR` shows no data and
  TX empty, and retries from the RX tasklet after draining. Fix candidates once confirmed: runtime
  suspend returns `-EBUSY` while host-wakeup is high, plus an autosuspend delay so the trailing bytes
  land first (and far fewer RTS toggles per burst).
- **Done, hardware session 6** (see Current state): **H1b confirmed** (all 6 line errors = the chip
  raising host-wakeup while the suspend callback runs; its RTS drop meets bytes on the wire), and
  **the OBEX crash caught**: SDMA read error at address 0 + L3 timeout -> `BUG_ON` in `omap3_l3_app_irq`.
- **Done, RX fix: kernel v26** (2026-12-18 ~22:25, off the phone, **not booted**): **0032**
  `Bluetooth: hci_nokia: Don't lower RTS while the chip wakes the host` (the runtime suspend returns
  `-EBUSY` while host-wakeup is high), **0033** `Bluetooth: hci_nokia: Suspend the UART only after 100 ms
  of quiet` (autosuspend, 100 ms, set in probe so `power/autosuspend_delay_ms` sticks; `put_autosuspend`
  in `wakeup_handler()` and `nokia_dequeue()`); LOCAL = **0034**. Build, `W=1`, checkpatch (only
  Signed-off-by) clean. Images `build/zImage-n9-v26`, `-v26-rescue`, and **`build/zImage-n9-v26-dbg`**
  (v26 + the debug options + the uncommitted `kernel/debug/l3-sdma-dump.patch`, applied only by
  `scripts/build-dbg.sh`: every active SDMA channel's registers are printed before the L3 `BUG_ON`). Modules
  of both in `/srv/n9-rootfs` (same `hci_nokia` srcversion 26775A4AF3F768FE098D019). No "Tested on" lines yet.
- **Done, hardware session 7 on v26-dbg** (see Current state): 0 line errors under load, RTS 10-14
  changes per push, regressions pass; "Tested on" in 0032/0033. Also a udev rule so Bluetooth input
  devices are no power keys for logind (the phone powered off from one).
- **Done, crash reading off the phone (2026-12-18 ~23:20), no root cause yet:**
  - Session 6's oops registers, against v26's `omap3_l3_app_irq` disassembly (same 0x134-byte function as
    v25): status (r6:r7) = `0x80000` = **bit 19 only** (`L3_STATUS_0_DMARDIA_RSP`, which the driver counts
    as a timeout, hence the `BUG_ON`); error log (r8:r9) = `0x84000300` = **MULTI** (bit 31) + code 4
    in-band + initiator 3 (SDMA_RD_4) + cmd 0. The print drops "Multiple Errors" because
    `u8 multi = error & L3_ERROR_LOG_MULTI` truncates bit 31 (small upstream bug). With cmd 0 too, the
    logged **address 0 is most likely not a real source address**: don't hunt for a channel with source 0.
  - An in-band error at an SDMA read port = the read's target answered with an error, typically a
    module not clocked or held in reset (TI, linux-omap 2012). SDMA reads from a peripheral here:
    UART2 RX (request 52), McSPI RX, MMC reads.
  - The worry "UART2's port can runtime-suspend while open" does not hold on reading:
    `serdev_device_open()` takes a runtime-PM reference on the serdev controller, whose parents
    (serial port -> serial ctrl -> `4806c000.serial`) stay active with it; serial0-0's own suspends
    (`hci_nokia`) touch only RTS. Not checked on hardware.
  - So the channel dump decides. The dump's `ccr` names the device by its request line (bits 0-4 plus
    19-20): UART2 TX 51 / RX 52; others in `omap3.dtsi` `dmas`.
- **Done, hardware session 8** (see Current state): 56 pushes on v26-dbg, no crash (60 on v26); UART2's port
  never suspends while open.
- **Next:** (a) **the crash** is not seen on v26: keep booting **v26-dbg** with the catcher in Bluetooth
  sessions; if it comes back, read `l3 dbg: chNN ...` in `/var/lib/systemd/pstore/` (`ccr` request line:
  UART2 TX 51 / RX 52). Not yet repeated with session 3's load (LE clicker + speaker + PC, after a wedge
  recovery). (b) ~~the rest of Stage 2~~ (done 2026-12-19: Task 5 ruled, Task 6 SCO answer and the
  upstream series; the whole-branch review is at the top of this item).
  Speaker tests: sink at 15 % (owner).
- (Old, done) **hardware session 4** (owner present and listening; speaker + clicker + the PC). Before any
  test: arm `scripts/wait-nolo.sh <image>` in the background (catches a panic reboot, keeps
  pstore), stream `dmesg -w` to the host, start btmon with `-p StandardOutput=null`.
  1. Repeat on v25-nodma: 2 min A2DP **judged by ear** (PIO at 3.69 Mbaud), OBEX 5 MB with the clicker.
  2. Crash hunt on v25 (DMA): re-create the crash run: clicker (LE) + speaker (ACL) + the PC connected
     (AVRCP/A2DP from the PC), A2DP played first, a wedge + recovery, then 5 MB pushes in a loop
     (`build/hw/bt-20261218-s3/h2p.sh TAG 5`). If it panics: read `/sys/fs/pstore/*` after the catcher
     reboots it. **Debug image ready** (built 2026-12-18 ~21:10, not booted, not committed):
     `build/zImage-n9-v25-dbg` = the v25 tree + `PANIC_ON_OOPS`, `SOFTLOCKUP_DETECTOR` (panic on),
     `DETECT_HUNG_TASK` (60 s, warn only), `WQ_WATCHDOG`, `DEBUG_LIST`, `SCHED_STACK_END_CHECK`; own
     release `7.4.0-rc7-n9-dbg+`, so its modules sit **beside** v25's in `/srv/n9-rootfs` (v25
     untouched; same `hci_nokia` srcversion B02E56DCE6BC439F1B340C8). Rebuild:
     `scripts/dev.sh sh scripts/build-dbg.sh` (tree `build/kernel-dbg`, modules `build/modules-dbg`).
     Read off the phone: the reset ~10 s after the last sign = `panic=10`, not the 30 s watchdog
     (`-T 30 -t 5`), and v25 has no `PANIC_ON_OOPS`, so the crash was most likely an oops in IRQ/softirq
     context (UART2 DMA, musb/NFS) or an explicit panic; nothing in 0031's code stood out. On plain
     v25, `sysctl kernel.panic_on_oops=1` gives the same oops-to-pstore path without the debug image.
  3. Then add 0031's "Tested on" paragraph (session 3 Step 2), and rule on the fe/pe row: a real line
     problem; look at the baud divisor and whether the errors line up with LE events in btmon.
- Hardware session recipe (v25): boot `scripts/wait-nolo.sh build/zImage-n9-v25`, then re-arm it in the background as a crash catcher; on the
  phone `systemd-run --unit=btmon-cap -p StandardOutput=null btmon -w ...` first (without the `-p` it floods the NFS journal and A2DP stutters); the fifo `bluetoothctl` agent and
  helpers in the session B entry; `pairable on` before pairing. If the chip wedges: check 0028
  (`modprobe -r hci_nokia` returns in seconds), `modprobe hci_uart; modprobe hci_nokia`, then add
  the "Tested on" line to 0028's commit. The live root already has the obexd drop-in.
- Firmware and BD addresses never in the repo or this file: logs stay in `build/hw/bt-*/`.

## Hardware sessions

**2026-12-19 ~10:23-10:31 phone time (UTC; host 11:23-11:31 CET) (hardware, v27-dbg): Stage 2, hardware session 9, the review fixes.**
- Log `build/hw/bt-20261219-s9/` (gitignored): `boot.log`, `catcher.log`, `dmesg-stream.log`, `h2p.sh`,
  `t1-idle-wedge.log`, `t2a-down-while-wedged.log`, `t2b-wedge-after-down.log`, `t2c-down-at-timeout.log`,
  `t3-rfkill-power.log`, `t5-obex.log`, `t6-fallback.log`. Catcher armed (`NOLO_WAIT=7200`, from ~11:23 CET),
  `panic_on_oops=1`, battery 99 %, `hci_nokia` srcversion 1EC7C69B8550FC4230E7D8F. Peer: the PC only.
- Phone helpers (new, on the live root): `/root/wedge.sh` (checks the port is active, then UART2 MCR = 0x11,
  LOOP + RTS off) and `/root/snap.sh` (time, hci0 state, RX/TX errors, Powered). **Wedging needs
  `serial0-0` held active**: `echo on > /sys/bus/serial/devices/serial0-0/power/control` before `wedge.sh`
  (back to `auto` after). Otherwise the next command's runtime resume rewrites MCR and undoes the LOOP bit
  (MCR 0x11 -> 0x03, no timeout, seen at 10:24:18). The trigger is one command: `hcitool cmd 0x04 0x0001`.
- **Test 1, idle wedge (10:25:12): pass.** command tx timeout -> "controller not answering, resetting" ->
  hardware error -> back UP, Powered: yes, discovery finds devices. **No `Frame reassembly failed`** (sessions
  1-7 logged one per recovery): fits the stale-frame fix (0029).
- **Test 2, `hciconfig hci0 down` while wedged: pass.** Down 1.6 s after the command (before the 2 s timer):
  plain close, clear MCR, up OK; the next wedge recovers (10:26:11). Then 5 races with the down at
  1.95/2.0/2.02/2.05/2.1 s: the first two closed before the timer, the other three reset while still up; every
  up OK. The exact window from review finding 1 (timer firing after HCI_UP is cleared, which would print
  "command tx timeout" with no "resetting") was **not hit**: the code fix is unproven on hardware, but nothing
  got stuck.
- **Test 3, rfkill x3 + power off/on x3, then a wedge: pass.** All Powered: yes; the wedge recovers.
- **Test 5, OBEX 3 x 5 MB host->phone: pass.** sha256 3/3, 35-38 s each, no fe/pe/brk, HCI errors 0, no
  L3/oops, UART2 port never suspended.
- **Test 6, firmware fallback: pass.** `ti1273_le.bin` renamed on the live root and the driver rebound: "nokia/ti1273_le.bin
  not found, trying nokia/ti1273.bin", then init fails on LE Read Supported States (-38: no quirk without the
  LE file), `hci0` DOWN, no reset loop. Stage 1 saw an HCI Reset timeout with that file instead; either way
  the N9 needs the LE file. File restored, rebind -> UP, Powered: yes.
- **Test 4, a wedge during A2DP (10:35:43, owner present, ULT FIELD 3 at sink 0.15, `pw-play --volume 0.5`):
  pass.** `t4-wedge-a2dp.log`. 0x1001 timeout 5.2 s after the wedge -> one reset; `hci0` back ~0.6 s later; the
  speaker reconnected by itself ~26 s after; all 5 loop plays rc=0; HCI errors 0, no fe/pe/brk; the owner:
  "super clear, playing normally". Two notes:
  - one `Frame reassembly failed (-84)` 0.4 ms after the hardware error, as in session 7, but none in Test 1.
    Reading (not proven): `nokia_close()` turns flow control off, so the ACL bytes still queued go out and the
    LOOP wedge echoes them back as RX; with an idle link nothing is queued. A wedge-method artifact, before the
    recovery's setup, so not what 0029's stale-frame drop covers; the setup's negotiation was fine.
  - **the chip sent Hardware Error 0x23 itself**, ~70 ms after the recovery's setup finished (first one in any
    log). 0029's hw_error path reloaded again, back in 0.55 s. Cause unknown (maybe the speaker paging during
    setup); one occurrence, recorded, not chased.
- Session ended 10:38:33: `snap.sh` clean, catcher and `dmesg -w` stream stopped, `systemctl poweroff`.

**2026-12-18 ~22:02-22:47 phone time (UTC; host 23:02-23:47 CET) (hardware, v26-dbg): Stage 2, hardware session 8, the crash hunt.**
- Log `build/hw/bt-20261218-s8/` (gitignored): `loop.log`, `h2p.sh` (push without tracing), `dmesg-stream.log`,
  `catcher.log`; btmon `/root/btmon-s8.snoop`. Catcher armed, `panic_on_oops=1`, btmon with
  `-p StandardOutput=null`, battery 99-100 %. Peer: the PC only.
- **56 x 5 MB host->phone OBEX pushes, no crash**: all sha256 match, rc 0, 37-41 s each, HCI errors 0,
  no reset, no `l3`/oops line. With session 7's 4: **60 clean pushes on v26**, against 2 crashes in ~39 on
  v25 (by chance at v25's rate: ~4 %).
- **UART2's port never runtime-suspends while open**: `4806c000.serial` `runtime_suspended_time` 27013 ms
  before the first push and after the 56th (the reading in Next steps 1 holds).
- SDMA channels (debugfs): `dma0chan21`/`22` = UART2 rx/tx, `23` = SHAM rx, McSPI x4 and MMC2 0-19, two
  "in-use" (20, 24).
- Reading: the crash came only on v25, i.e. with ~14 600 RTS changes per push (each in an LCR 0xbf window,
  where offset 0 is DLL, not RHR) and ~7 300 serial0-0 suspend/resume cycles; v26 removed both. How that
  would give an SDMA in-band error is not understood, so this is a strong correlation, not a cause.
- Ended with `systemctl poweroff` at 22:47:39, catcher stopped first, battery 100 %. Session 3's load (LE
  clicker + speaker + PC, a wedge recovery, then pushes) not repeated: next session, then the rest of Stage 2.

**2026-12-18 ~21:35-21:52 phone time (UTC; host 22:35-22:52 CET) (hardware, v26-dbg): Stage 2, hardware session 7, the RX fix.**
- Log `build/hw/bt-20261218-s7/` (gitignored): `rxtrace-load-{1..4}.txt`, `wedge-a2dp.log`, `uartpoll-s7.log`,
  `btmon-s7.snoop`, `s7-kernel-journal.log`, `s7-boot1-kernel-journal.log`. Catcher armed, `panic_on_oops=1`,
  battery 99-100 %. Peers: the PC, the ULT FIELD 3 (sink at 15 %: **the owner asked for a much lower speaker
  volume**: `wpctl set-volume @DEFAULT_AUDIO_SINK@ 0.15` + `pw-play --volume 0.5`), the Free3-R clicker.
- **The RX fix works:** 4 x 5 MB pushes with session 6's load (btmon to NFS + poller), traced: sha256 all
  match, **0 line errors** (session 6 on v25: 6 in 4), **10-14 RTS changes per push** (v25: ~14 600), no
  RTS drop with a wakeup IRQ inside the suspend callback, 0 HCI errors. Times 44, 38, 40, 67 s (the 67 s
  not examined). ~8 200 `rpm_suspend` events per push are autosuspend checks that return early.
- Regressions pass: inquiry clean; A2DP 4 x 30 s, owner: "super clean"; clicker 72 input events; a provoked
  wedge during A2DP (MCR 0x11 at 21:48:46.2) detected and reset at 21:48:51.4 (5.2 s), speaker and clicker
  back by themselves, the loop played on (5/5 rc=0), owner: "clean, no issues". "Tested on" added to 0032/0033.
- **New: the phone powered itself off** (21:45:02 `systemd-logind: Power key pressed short` -> Powering off,
  3 s after an A2DP start; not a crash, pstore unchanged). logind watched **Bluetooth input devices as power
  buttons** (udev's 70-power-switch.rules tags every key device: the speaker's AVRCP input and the clicker's
  keyboard); one of them sent KEY_POWER (which one unknown). Fix: `rootfs/overlay/etc/udev/rules.d/
  71-n9-bt-no-power-switch.rules` (`ID_BUS=="bluetooth"` -> `TAG-="power-switch"`; **it never worked,
  replaced 2026-12-19 by `70-power-switch.rules`, Next steps 1a/4a item 2**), also on the live root;
  after it logind watches only `twl4030_pwrbutton`.
- The OBEX crash did not recur (4 pushes; ~39 pushes since the first crash, 2 crashes).
- Ended with `systemctl poweroff` at ~21:52, catcher stopped first, battery 100 %.

**2026-12-18 ~21:14-21:35 phone time (UTC; host 22:14-22:35 CET) (hardware, v25-dbg): Stage 2, hardware session 6, RX-error trace + the crash caught.**
- Log `build/hw/bt-20261218-s6/` (gitignored): `rxtrace-{auto-1,auto-2,load-3..6}.txt` (ftrace), `rxtrace.sh`,
  `rxtrace-ana.py`, `h2p.sh`, `dmesg-ramoops-1.txt` (the crash), `btmon-s6.snoop`, `uartpoll-s6.log`,
  `s6-kernel-journal.log`. PC peer only, `power/control` = `auto`, battery 99-100 %.
- **H1b confirmed: every line error is the runtime-suspend race.** 6 x 5 MB pushes under kprobes
  (`serial8250_read_char` with an LSR error bit, `__omap8250_set_mctrl`), the wakeup IRQ and serial0-0's rpm
  events. ~7300 suspend/resume cycles per push (one per ACL burst, ~2 ms apart); RTS drops 91 µs-10 ms
  (median 213 µs) after host-wakeup falls. Pushes 1-2 without btmon/poller: 0 errors; 3-6 with btmon to
  NFS + 0.5 s poller (as session 5): 6 errors (`lsr` 0xed/0xe5/0xe9 = PE and/or FE), **all 6 in the same
  sequence**: the kworker enters `rpm_suspend` (usage 0), the chip raises host-wakeup 30-60 µs later and
  starts sending (RTS still up), the callback's RTS drop lands 60-270 µs after the IRQ and the byte on the
  wire meets LCR 0xbf. Races (wakeup IRQ inside the suspend callback): 1-8 per push, 16 in pushes 1-4,
  2 errors; the kernel is VOLUNTARY-preempt, so the IRQ thread cannot stop a suspend already running.
- **The OBEX crash came back and was caught** (21:18, start of push 3, unloaded run): `In-band Error seen
  by SDMA_RD at address 0`, `WARN` in `omap3_l3_app_irq`, then its `BUG_ON` for an L3 **timeout** ->
  "Fatal exception in interrupt" -> catcher rebooted v25-dbg; record in `/var/lib/systemd/pstore/`
  (systemd-pstore moves `/sys/fs/pstore` there at boot; **look there, not in /sys/fs/pstore**). Not a
  Bluetooth code path: some SDMA channel read address 0 (a bad source address) or a target with its
  clocks off. SDMA users: McSPI x4, MMC2, SHAM rx, UART2 rx/tx, two unnamed "in-use". Note: **UART2's own
  `autosuspend_delay_ms` is 0** (8250_omap sets -1 only for ports without a serdev child), so the UART
  port itself can runtime-suspend while open.
- Ended with `systemctl poweroff` at ~21:35, catcher stopped first, battery 100 %.

**2026-12-18 ~20:50-21:05 phone time (UTC; host 21:50-22:05 CET) (hardware, v25-dbg): Stage 2, hardware session 5, runtime PM `on` vs `auto`.**
- Log `build/hw/bt-20261218-s5/` (gitignored): `runs.txt` (push, mode, UTC start/end, result),
  `h2p-{on,auto}-N.txt`, `uartpoll-*.log` (copied from the phone), `btmon-s5.snoop`, `s5-kernel-journal.log`,
  `dmesg-stream.log`, `srej.txt`. One boot of v25-dbg, catcher armed, `panic_on_oops=1`, btmon with
  `-p StandardOutput=null`, battery 99-100 %. Peer: the PC only (clicker off, so **no LE link**).
- 16 x 5 MB host->phone OBEX pushes, 37-41 s each, `serial0-0/power/control` alternating `on`/`auto`
  (on first in round 1, auto first in round 2). All sha256 match, rc=0, no reset, HCI errors 0, no crash.
- **Line errors: `on` 0 in 8 pushes; `auto` 7 in 8** (pe x4 in round 1; fe, brk, fe in round 2).
  Round 2's two fe ticks did damage: 21:00:47.7 `ACL packet for unknown connection handle 192` (a
  corrupted byte reached HCI with DMA on) and 21:03:58.96 13 x `Frame reassembly failed (-84)`.
  The two pe ticks in push 6 match lone SREJs exactly (20:55:12.0, 20:55:24.98).
- Not line errors: each push has one burst of 19-57 SREJs ~9 s before its end, **in both modes**. It is
  ERTM local busy: the phone sends RNR (obexd behind, writing to the NFS root), the in-flight frames
  are dropped, then RR(P) and an SREJ per dropped frame. So count only lone SREJs (and the
  session 4 analysis counted single SREJs only, fine).
- So no LE link is needed for the errors; the cause is in the runtime-PM path (0027's RTS toggle on
  suspend/resume, or the chip's side around `host-wakeup`).
- Ended with `systemctl poweroff` at 21:05:49 (off the network in ~9 s), catcher stopped first, battery 100 %.

**2026-12-18 ~20:13-20:41 phone time (UTC; host 21:13-21:41 CET) (hardware, v25-nodma + v25-dbg): Stage 2, hardware session 4.**
- Log `build/hw/bt-20261218-s4/` (gitignored): `a2dp-nodma.log`, `h2p-nodma-le{1,2}.txt`, `wedge-a2dp.log`,
  `h2p-dbg-{1..9}.txt`, `dmesg-stream-{nodma,dbg}.log`, `catcher*.log`; on the live root btmon
  `/root/btmon-s4-{nodma,dbg}.snoop`, kernel journals `/root/s4-{nodma,dbg}-kernel-journal.log`. Two boots: v25-nodma, then
  `systemctl reboot` into **v25-dbg through the armed catcher** (so 7.4 reboots do reach NOLO's USB mode
  when the catcher polls). `kernel.panic_on_oops=1` set on v25-nodma too. Battery 99-100 %.
- **v25-nodma:** 2 min A2DP to the ULT FIELD 3, 4/4 rc=0, 0 line errors, owner: "completely clear".
  OBEX 5 MB x2 with the clicker (LE) up: sha256 match, 66-67 s, **brk +1 per push, no fe/pe/oe**.
- **v25-dbg (DMA):** clicker + speaker, A2DP, a provoked wedge (MCR 0x11 at 20:23:02.7): command 0x1001
  tx timeout + reset at ~5 s, 3/3 plays rc=0, both devices back, 0 HCI errors (0031's second hardware pass).
  Then **9 x 5 MB pushes from the PC (6 alone, 3 with A2DP playing): all sha256 match, 0 HCI errors,
  no crash, no lockup/hung-task/workqueue/list warning, no D state.** Line errors over the 9: fe 1,
  pe 3, brk 3 (counts pooled with the wedge's reset noise; no `oe`). So the session 3 crash has not come back in
  16 pushes since; cause still unknown.
- **A2DP + OBEX at once: the owner heard stutter.** CPU 0 % idle (pw-play, btmon to NFS, obexd,
  bt-obex, the 0.5 s poller), the push slowed from 65 to 112 s; all 8 plays rc=0. The owner: a 2011
  phone, accept it if it is CPU (it is, with this harness); not chased.
- Ended with `systemctl poweroff` at 20:41:39 (off the bus in <25 s), catcher stopped first, battery 100 %.

**2026-12-18 ~19:04-20:02 phone time (UTC; host 20:04-21:02 CET) (hardware, v25 + v25-nodma): Stage 2 Task 5, hardware session 3.**
- Log `build/hw/bt-20261218-s3/` (gitignored): `a2dp-normal*.log`, `wedge-a2dp.log`, `wedge2.log`,
  `h2p-*.txt` (one per OBEX push), `reboot-prevboot.log`, `dmesg-stream*.log`, `a2dp-nodma.log`; helper
  `h2p.sh TAG MB` (one 5 MB host->phone push with 0.5 s UART2 polling, prints counters + sha256). btmon
  `/root/btmon-s3b.snoop`, `/root/btmon-s3-nodma.snoop` on the live root. Three boots (v25, v25 again after
  the crash, v25-nodma). Battery 99-100 %. Devices: ULT FIELD 3, Free3-R clicker, Keychron (off
  half-way), the PC.
- **Harness trap: btmon in a systemd unit logs every packet to the journal**, and the journal is on the
  NFS root over USB: during A2DP the CPU hit 0 % idle (52 % sys, 35 % softirq, 1.4 M musb IRQs,
  journald in D state, the journal grew to 864 MB) and **the owner heard stutter**. Always start it as
  `systemd-run --unit=btmon-cap -p StandardOutput=null btmon -w <file>`. (Session 2's command had the same
  flaw.) With that, A2DP takes ~46 % CPU (DMA) / ~36 % (no DMA) and plays clean (4/4, owner: fine).
- **Step 1 pass:** normal use (clicker + Keychron LE, speaker A2DP, OBEX): 0031's "controller silent,
  checking it" never fired, 0 resets, 0 HCI errors.
- **Step 2 pass (Review Focus 4):** wedge during A2DP (`serial0-0/power/control` = `on`, MCR 0x11 at
  19:21:11.4): "controller silent, checking it" 19:21:14 -> `command 0x1001 tx timeout` + "controller not
  answering, resetting" 19:21:16 -> setup done 19:21:17; clicker reconnected 19:21:23, the speaker's A2DP
  transport resumed 19:21:42, the playback loop finished (3/3 rc=0); no D state, PipeWire/WirePlumber 0
  restarts, HCI errors 0. 0031 needs its "Tested on" paragraph (not added yet).
  Note: the port's PM files are `/sys/bus/serial/devices/serial0-0/power/`, not `serial0-0/../power`.
- **Step 3, UART fe/pe** (5 MB host->phone pushes, all sha256 match, no `oe` anywhere):

  | Image | LE link | Pushes | Line errors | Time per 5 MB |
  |---|---|---|---|---|
  | v25 (DMA) | clicker | 4 (+1 crashed) | pe +2 in 4 pushes | 51-66 s |
  | v25 (DMA) | none | 2 | 0 | 42 s |
  | v25-nodma (PIO) | clicker | 2 | pe +1, brk +1 | 53-57 s |

  So **not a DMA error-attribution artefact** (PIO counts too), and it follows an LE link being up (small
  counts: a hypothesis, not proven). Plan reading: "both count: a real line problem, look further". Ideas:
  the WL1273 sends LE events in the gaps of a busy BR/EDR RX stream; check the baud/clock (3.69 Mbaud from
  48 MHz: 48e6/13 = 3.692 MHz, divisor exactness) and whether the errors line up with LE connection events
  in btmon. No payload byte was hit (hcierr 0, sha256 match), so H4 framing seems to catch them.
- **New: kernel crash during an OBEX push (v25, DMA).** Second 5 MB push after the wedge recovery, links:
  clicker (LE), speaker (ACL) and the PC (ACL, it had connected AVRCP at 19:23:28). 1 MB had arrived (file
  mtime 19:25:37), the poller's last line 19:25:35, then the phone reset at **19:25:47.9** (host USB
  disconnect), i.e. ~10 s later = `panic=10`, not the 30 s watchdog. The NFS journal ends at 19:25:15
  (journald lags); pstore was empty because the phone went NOLO -> Harmattan before we booted v25 again.
  **Not reproduced:** the same push again, a provoked wedge + recovery + two pushes, two pushes without LE,
  two on no-DMA: 7 clean. Suspects: 0031 (new in v25: delayed work armed per TX packet, cancelled per RX)
  or anything else on the OBEX RX path; nothing proves either. **Catch it next time:** keep
  `scripts/wait-nolo.sh <image>` armed in the background during every test: after a panic NOLO's
  USB mode (0105) shows for ~2.5 s, the catcher boots our kernel at once and the panic stays in
  `/sys/fs/pstore` (`PSTORE_CONSOLE=y`). Also stream `dmesg -w` to the host. The kernel has no
  soft/hard lockup detector (`SOFTLOCKUP_DETECTOR` off): consider turning it on for debugging.
- **`systemctl reboot` from 7.4 did reach NOLO's USB mode** (0105) with the catcher armed and booted
  v25-nodma without the owner: the older note that 7.4 reboots skip NOLO needs a re-check (maybe it
  depends on the catcher already polling).
- Not done: the owner was away during the no-DMA A2DP run (4/4 rc=0, no `oe`, no new line errors, CPU
  64 % idle), so it was not judged by ear: repeat. My `pkill -f` on the host killed its own shell again
  (no phone effect): never use it.
- Ended with `systemctl poweroff` at 20:02:41 (off the network in 9 s), battery 100 %. Journal
  vacuumed to 32 MB.

**2026-12-18 ~17:03-18:21 phone time (UTC; host 18:03-19:21 CET) (hardware, v24): Stage 2 Task 4, hardware session 2.**
- Log `build/hw/bt-20261218-s2b/` (gitignored; `snap.log`, `stress-*.log`, `natural-wedge*`,
  `uartpoll-5mb.txt`, `wedge-a2dp*.log`); btmon `/root/btmon-s2b.snoop` and kernel journal
  `/root/s2b-kernel-journal.log` on the live root. Battery 100 % throughout. Ledger
  `.superpowers/sdd/2026-12-18-n9-bluetooth-stage2/progress.md` has each step.
- **BLE clicker (Free3-R, HoG): pass.** Plain `pair` bonded (fresh-link path), no Security Request.
  Buttons: KEY_VOLUMEUP, KEY_VOLUMEDOWN, KEY_HOMEPAGE ("Free3-R Keyboard"; a "Stylus" pointer node stays
  silent). Off/on: reconnects in ~6 s by itself, inputs come back.
- **Finding 1 fix (0030): confirmed.** Keychron removed, `scan le` + `pair`: the race happened on its
  own (Pair Device 37 ms after LE Connection Complete, LE Read Remote Used Features still pending =
  `BT_CONFIG`). Pair Device now waits for SMP (Success after 2.1 s) and bonds; 86 keys in `evtest`.
- **Natural wedge, recovered by 0029 unattended** (17:07:47): at the end of a BR/EDR scan, Stop
  Discovery -> Inquiry Cancel OK -> **LE Set Scan Enable (disable, 0x200c) never answered**, two LE HID
  links up. tx timeout -> reset -> firmware reloaded, `hci0` back in ~0.7 s, the clicker and Keychron
  reconnected. Same signature as both v20 wedges (0x200c after BR/EDR activity).
- **Stress** (`scripts/bt-stress.sh`): inquiry 100: ok 95 (empty rounds: only 1-3 discoverable BR/EDR
  devices nearby), 0 errors, no wedge. power 12: 12/12 `Powered: yes`, 0 errors; kernel Set Powered
  off 3-38 ms / on 124-329 ms (the script's 2.2-3.7 s wall time is mostly two `bluetoothctl` starts at
  ~0.7 s each). OBEX 20 MB: host->phone sha256 ok (251 s, ~82 KB/s), phone->host sha256 ok (263 s).
  A2DP 10 min to the ULT FIELD 3: owner "crystal clear", one very short crackle once; no UART/HCI error.
- **New: UART line errors under sustained RX.** During the 20 MB host->phone push: fe 1, pe 8, brk 1;
  a 5 MB re-run with 0.5 s polling: fe +1, pe +4 mid-transfer with the port runtime-active (not a PM
  edge). hcierr 0, 0 frame reassembly errors, **sha256 intact** both times (OBEX has no checksum, so no
  payload byte was hit). Stage 1's 3 MB push had none (no LE HID links up then: a hypothesis). TX-heavy
  loads (A2DP, phone->host) added none. Task 5's line-error row now reads "seen".
- **New: Review Focus 4 fails, a wedge during pure A2DP is not detected.** Wedge held (MCR 0x11, port
  held active) during playback: 145 s, no reset. 0029 triggers only on an HCI command timeout; A2DP sends
  only ACL, and the core's `link tx timeout` (45 s) is checked only when new ACL is queued (a blocked
  `pw-play` queues none). In a first, unheld run it fired after 87 s and killed the link. After release
  everything came back: speaker reconnect + playback, PipeWire/WirePlumber 0 restarts, no D state.
  Candidate fix (owner to rule): a timeout in 0028's bounded TX-drain wait also calls `hci_reset_dev()`.
- Harness, fixed on hardware: bluetoothctl colours `[NEW]`/`[CHG]` (strip ANSI); `bt-obex -s` reads
  Accept on stdin (`yes |`, stop with SIGKILL) and starts obexd on demand (wait for the OBEX Object Push
  UUID); KDE saves pushes to `~/.cache/obexd` and its prompt times out after 60 s; `bt-obex -p` exits 0
  on a failed transfer. The host had lost its bond to the phone again (host `Paired: no`): removed both
  sides, re-paired over BR/EDR with `bt-peer.py agent`. My `pkill -n bluetoothctl` killed the fifo agent
  once (restart: `systemctl reset-failed btctl` + the `systemd-run` line): never pkill on the phone.
- Not done: MOMENTUM 4 (owner skipped), forced `connect`+`pair` race (the natural race covered it).
- Ended with `systemctl poweroff` (off the network in ~18 s). Bonded on the phone: the PC (re-paired),
  Samsung keyboard, Keychron (re-paired), ULT FIELD 3, Free3-R clicker.

**2026-12-18 ~16:21-16:50 phone time (UTC; host 17:21-17:50 CET) (hardware, v22 + v23 module): Stage 2 Task 2, hardware session 1.**
- Log `build/hw/bt-20261218-s2a/` (gitignored): `snap.log`, `wedge*.log`, `dead*.log`, `unload*.log`,
  `natural*.log`, `finding1*`, `btmon-s2a.snoop`, `s2a-kernel-journal.log`. Battery 100 % throughout.
  Ledger `.superpowers/sdd/2026-12-18-n9-bluetooth-stage2/progress.md` has each step.
- **Synthetic wedge:** hold UART2 active (`echo on > /sys/bus/serial/devices/serial0-0/power/control`,
  check `runtime_status` = `active`), then `busybox devmem 0x4806c010 8 0x11` (MCR: LOOP on, RTS off;
  idle value 0x03). TX stalls (LSR 0x00). The rootfs has no `devmem` command: use `busybox devmem`.
  **Never touch the registers while the port reads `suspended`.** Set `power/control` back to `auto` after.
- **Step 1 pass:** cold boot, `hci0` UP RUNNING and in `bluetoothctl list` (Review Focus 1).
- **Step 3 pass (3 wedges, Samsung keyboard connected):** `command 0x200c tx timeout` -> `controller not
  answering, resetting` -> `hardware error 0x00, reloading firmware` -> UP in ~2-3 s, `Powered: yes`,
  exactly one reset each, the keyboard reconnected by itself with its stored key, 344 key presses
  after the first, scans 4-5 devices, errors 0, no D-state task. One `Frame reassembly failed (-84)`
  per recovery (noise while the chip resets; line counters stay 0).
- **Step 4 pass (Review Focus 2):** chip held dead for 20 s -> one reset, setup `CTS not received` /
  `Reset failed: -110`, `hci0` DOWN, no loop. **Known limit:** after a failed recovery,
  `bluetoothctl power on` fails (bluetoothd: `Invalid Index`; mgmt hides an index with `HCI_SETUP`
  set), while **`hciconfig hci0 up` brings it back** (`Powered: yes`); a re-probe also works.
  (The test's LOOP bit survives a failed setup, because the baud rate is already the init rate and the
  UART registers are not rewritten: write MCR 0x03 by hand to play "chip alive again".)
- **Step 5 failed on v22, fixed (v23):** unloading while wedged returned (no D state) but took
  **30.8 s**: `ttyport_close` -> `tty_port_close_start` -> `uart_wait_until_sent` waits out
  `closing_wait` for bytes stuck in the UART **FIFO** behind autoCTS; 0028's
  `serdev_device_write_flush()` empties only the software buffer. Fix folded into **0028**:
  `nokia_close()` also turns flow control off. With the new module: **0.8 s**, twice, re-probe UP;
  recovery re-checked with it.
- **Step 6:** no natural wedge in 10 cycles of LE scan + GATT read to the PC + a BR/EDR connect
  (5x `bluetoothctl connect`, which the PC answered `br-connection-canceled`; 5x `l2ping` 3/3).
- **Step 7, Finding 1:** reproduced once (`auth failed 0x05`, `Paired: yes, Bonded: no`), then
  `pair` **succeeded twice** with heavier debug logging (the Keychron is now bonded). The kernel did
  the same in all three: `pair_device` -> Pairing Request -> an early `le_pairing_complete_cb status
  0` -> `tk_request` -> user confirm; the failing run differed in that the **LE connection was
  already being set up** (bluetoothd auto-connect after the scan) when Pair Device arrived, and
  `smp_conn_security` ran with no SMP context (`conn 00000000`); bluetoothd then sent a negative
  confirm reply. **No Security Request from the keyboard in any of the three runs**, so the session B
  explanation needs revisiting. Kernel log lines with function names are in journald
  (`s2a-kernel-journal.log`): the 16 KB dmesg buffer overflows with `l2cap_core` debug on.
- Tooling: `pgrep -f`/`pkill -f` on the host matched its own shell again (killed the command);
  use `ps -eo pid,args | grep "[b]t-peer.py"`. The phone's `bc` is missing: use `$(( ))`.
- Ended with `systemctl poweroff` (off the network in ~9 s). Bonded on the phone: the PC, Samsung
  keyboard, Keychron, ULT FIELD 3.

**2026-12-18 ~14:12-15:31 phone time (UTC; host 15:12-16:31 CET) (hardware, v21): Task 5 session B done.**
- Log `build/hw/bt-20261218-sessB2/` (gitignored; `snap.log` has before/after snaps per device);
  phone btmon captures `/root/btmon-sessB2b.snoop` and `/root/btmon-sessB2c.snoop` on the live root.
  Two boots (the owner powered the phone off by mistake after the first). Battery 100 % throughout.
- An earlier session B attempt the same afternoon (host 14:47-15:05, log `build/hw/bt-20261218-sessB/`,
  never written up) got the Samsung keyboard connected but not bonded, and hit the Keychron failure below.
- **Result table** (all 0 HCI errors, UART2 fe/pe/brk 0, no wedge; ~1.8 MB TX by the end):

  | Profile | Peer | Result |
  |---|---|---|
  | Classic HID keyboard | Samsung EJ-CT800 (SSP passkey entry) | pass: bonded (authenticated key, stored), reconnects on a key press, 129 key presses in `evtest` |
  | LE HID keyboard (HoG) | Keychron V3 Max (LE, legacy Just Works) | pass: bonded, keyboard + mouse uhid inputs, 262 key events |
  | A2DP | Sony ULT FIELD 3 | pass: SBC, `a2dp-sink`, 30 s WAV via `pw-play` as `n9`, owner: clean; ~1.6 MB over the UART during playback |
  | HFP/HSP signalling | Sony ULT FIELD 3 | pass: `headset-head-unit`, mSBC, sink + mic source appear; back to A2DP. No SCO audio opened (later phase) |
  | A2DP | Sennheiser MOMENTUM 4 | not done: the headphones answer the IO capability reply with "Pairing Not Allowed" (0x18), 3 tries; plain ACL connects. Retry with Bluetooth off on the owner's other devices |
  | Mouse | none | not done (no Bluetooth mouse at hand; the Keychron's mouse interface appeared) |
- **Agent harness that works** (no tty needed): `systemd-run --unit=btctl sh -c 'tail -n0 -f /root/btctl.in |
  bluetoothctl --agent KeyboardDisplay > /root/btctl.out 2>&1'`, then append commands (`power on`,
  `pairable on`, `default-agent`, `pair <addr>`, `yes`) to `/root/btctl.in` and read `btctl.out`.
  Helpers on the live root: `/root/pairpk.sh <name-regex> [le]` (scan, pair, print the passkey at once),
  `/root/connpk.sh <name-regex>` (LE: remove, `scan le`, `connect` instead of `pair`, answer yes),
  `/root/pkwatch.sh` (passkey to the console; unused in the end, the passkey was given in chat).
  The keyboard gives 30 s for passkey entry. `pgrep -f`/`pkill -f` over ssh match their own command
  line: twice this killed the session's own ssh or the btmon capture.
- **Finding 1 (LE pairing, kernel/BlueZ interplay):** `pair` to the Keychron fails every time with
  `auth failed 0x05` and leaves `Paired: yes, Bonded: no`. btmon: the keyboard sends an SMP Security
  Request as soon as the link is up; the kernel answers MGMT Pair Device with **Success 7 ms after the
  command, before SMP ran**; bluetoothd marks the device paired; when the real Just Works confirm
  (hint 1) comes, BlueZ 5.82 `device_confirm_passkey()` sees a "paired" device and its default
  `JustWorksRepairing = never` sends a negative reply -> SMP "Passkey entry failed". Workaround: LE
  `connect` (not `pair`), the agent answers "Accept pairing" -> bonded. Upstream-worthy; which path in
  `pair_device()`/`hci_conn_security()` returns 1 early is not pinned down yet (pairing already started by
  the Security Request is the suspect). Stage 2 plan item. **Resolved in Stage 2 Task 3 (v24,
  patch 0030; see Next steps 1):** the Security Request was not the cause (none in the Stage 2
  captures). Pair Device came while the LE link was still in `BT_CONFIG`, so `smp_conn_security()`
  hit `!conn` (no L2CAP yet) and returned 1; the rest of this paragraph (bluetoothd thinks it is paired,
  negative reply to the confirm) follows from that.
- **Finding 2:** the first Keychron bond never reconnected (no advertising heard for minutes; LED
  blue on key press). A second bond (owner re-entered pairing) stayed connected and worked. Probably
  keyboard-side; re-check after a power cycle when the Keychron is used again.
- **Finding 3:** the ULT FIELD 3 in pairing mode was never found by the phone's inquiry (only its
  "LE-ULT FIELD 3" companion advertisement). It was paired by paging its known classic address:
  `l2ping` loop until the link is up (holds the ACL so bluetoothd creates the device), then `pair`.
  `hcitool cc` alone drops the link before bluetoothd registers the device. bluetoothd has no
  `ConnectDevice` (needs `-E`). Inquiry finds other classic devices fine, so likely speaker-side.
- 0028's wedge path is still unchecked on hardware (no wedge in A or B).

**2026-12-18 ~13:27-13:45 phone time (UTC; host 14:27-14:45 CET) (hardware, v21): Task 5 session A finished.**
- Log `build/hw/bt-20261218-v21/` (gitignored); phone btmon capture `/root/btmon-v21.snoop` on the
  live root (`systemd-run --unit=btmon-cap btmon -w ...` at boot). Battery 100 % at boot.
- **No wedge** in this session (LE GATT, BR/EDR OBEX + PAN, LE connects interleaved). End snap:
  `hci0` UP RUNNING, HCI errors 0, UART2 fe/pe/brk 0, ~3 MB TX. So 0028's wedge path
  (`modprobe -r` returns, re-probe recovers) is **still unchecked on hardware**.
- **GATT read: pass.** Host `bt-peer.py gatt` + `agent`; phone `gatttool -t public -b <host>
  --char-read --uuid=6e390002-...` -> `n9-gatt-ok`. LE only, no pairing needed.
- **The host had lost its half of the bond** (host `Paired: no`, phone still bonded; cause not in
  the host journal, maybe removed in KDE). Symptom: phone sends its link key, host asks for SSP,
  auth failure 0x05, obexd "Connection refused". Fix: `bluetoothctl remove` on both sides,
  phone `pairable on`, `pair`, `trust`: bonded both sides.
- **OBEX phone->host: pass.** Phone as `n9`: `runuser -u n9 -- env XDG_RUNTIME_DIR=/run/user/1000
  DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus bt-obex -p <host> <file>`; owner clicked
  Accept in KDE; 3 MB lands in `~/Downloads`, sha256 matches. (bt-obex prints two harmless
  GLib-CRITICAL ref-count lines at exit.)
- **PAN: pass.** Owner ran `sudo host/bt-peer.py nap`. The phone first said "Network service is
  not supported" (its SDP cache of the host predates NAP): `bluetoothctl connect <host>` refreshes
  it. Then `bt-network -c <host> nap`, `bnep0` up, `ping -I bnep0` 20/20, RTT 13-63 ms.
  **Ping with `-I bnep0`**: without it, 10.77.0.1 answers over USB (the host owns it) and a broken
  PAN looks like a pass (happened once).
- **HoG: not done (harness).** The phone's LE SMP failed with "Numeric comparison failed" sent by
  the phone itself: one-shot `bluetoothctl` leaves no agent, and `bt-agent` asks yes/no on stdin
  (EOF = no). `yes yes | bt-agent -c NoInputNoOutput` (unit `bt-agent-yes`) answers, but then
  `bluetoothctl connect` picked BR/EDR (the dual-mode host is BR/EDR-bonded), so no HoG input
  device. Next try: a real LE device in session B, or connect LE explicitly (pair LE right after
  `scan le` with the agent running, or remove the device and `ConnectDevice` with
  `AddressType public`).

**2026-12-17 23:12-23:42 (hardware, v20): Bluetooth Task 5 session A (host peer), partly done.**
- Log `build/hw/bt-20261217-t5/` (gitignored). 26 min, battery 98 % (charging). Ledger has the detail.
- **Bond fixed:** v19's pairing was non-bonding because the phone's adapter was not bondable
  (`Pairable: no`: the kernel then forces a no-bonding auth requirement). `bluetoothctl pairable on`
  before `pair`: link key stored on both sides, `Bonded: yes` across a reconnect.
- **Pass:** RFCOMM echo; OBEX host->phone 3 MB, sha256 match, ~105 KB/s, 0 errors; LE scan finds
  `n9-peer`, LE connect and service discovery. fe/pe 0 through all of these.
- **obexd on the phone registered no servers** (peer: "Unable to find service record"): a BlueZ 5.82
  startup race. Server profiles register only from the `org.bluez` name watch, and Debian's
  Evolution phonebook lookup at plugin init lets the watch fire before the servers exist (fixed
  in BlueZ master). Fix: rootfs drop-in `etc/systemd/user/obex.service.d/n9-no-phonebook.conf`
  (`obexd -P pbap,irmc`), also applied to the live root.
- `host/bt-peer.py`: 3 bugs fixed (rfcomm crash on reset, `add_signal_receiver` TypeError,
  obex-agent crash when the desktop's agent (KDE bluedevil) already holds obexd).
- **Not done:** OBEX phone->host (the owner clicks Accept in KDE), PAN (owner runs
  `sudo host/bt-peer.py nap`), GATT read (LE pairing prompts + `bluetoothctl connect` picks BR/EDR
  for the dual-mode PC; use `gatttool -t public -b <host> --char-read --uuid=...` with
  `bt-peer.py agent` running), HoG, all of session B.
- **Chip wedge, twice:** after LE scan/connect to the dual-mode PC, BR/EDR `Create Connection`
  (0x0405) times out, UART2 `brk` +1, then RX goes silent (rx counter frozen, TX growing). Power
  off fails (its commands time out). The 1st time a re-probe recovered. The 2nd time `modprobe -r
  hci_nokia` hung in D state: `nokia_dequeue()` calls `serdev_device_wait_until_sent(serdev, 0)`,
  which waits forever when CTS never rises (stack in `rmmod-hang.log`); poweroff then took ~3.5 min.
  Trigger not pinned down yet (no btmon capture of a wedge).

**2026-12-17 23:04-23:08 (hardware, v20): the RX fix works.**
- Log `build/hw/bt-20261217-v20/` (gitignored). ~4 min, `systemctl poweroff`, battery 95 %.
- Runtime PM `auto`, two inquiry scans: 5 and 4 devices; fe/pe/brk 0 throughout (v19 started
  at fe 4 from boot), 0 reassembly, 0 malformed, hci errors 0. **Pass.**
- v19's `hci_nokia.ko` (8250 fix 0026 only, old runtime PM), one scan: fe +7, pe +5,
  8 reassembly errors, 1 device, stuck `Discovering: yes`. **0027 is the cure**; 0026 alone is
  not enough (kept: the MCR/EFR order is still wrong without it). Reload note: `modprobe -r
  hci_nokia` also drops `hci_uart`, so `modprobe hci_uart` before an `insmod`.
- v20 module back, runtime PM `auto`: ACL connect to the PC, 3 power cycles (off 141-304 ms,
  on 251-278 ms), 0 new errors.
- **The v19 pairing did not last**: `Paired: no`, `Bonded: no`, `auth failed 0x0e` at
  disconnect, so no profiles. Task 5 starts with a re-pair and finding out why no link key was
  stored.

**2026-12-17 22:44-22:58 (hardware, v18 image, v19 modules): Bluetooth bring-up (BT plan Task 4).**
- Log `build/hw/bt-20261217-v19/` (gitignored). 14 min, `systemctl poweroff`, battery 94 %.
- **v18 failed:** `hci0` DOWN, `0x201c` still failed. On 7.4 `HCI_QUIRK_BROKEN_LE_STATES` only
  stops the core *using* `le_states`; `hci_init2_sync()` still sends the command and aborts on
  its failure. New core patch **0024** `Bluetooth: hci_sync: Don't fail init on broken LE Read
  Supported States`: with the quirk, a failed reply is ignored (warning). Not "skip the command"
  as the reference port does: that would zero `le_states` on btusb/QCA quirk users whose command
  succeeds (`is_advertising_allowed()` reads it without the quirk). 0025 = the quirk (message
  fixed), LOCAL = 0026. Tested by reloading `bluetooth.ko` on the running v18 (BT=m; only it
  changed): `hci0` UP RUNNING, `btmgmt` powered br/edr le, the LE file loaded.
- **UART2 counters:** on 7.4 `/proc/tty/driver/serial_8250` (fe/pe/oe/brk printed only when
  nonzero); `bt-test.sh snap` reads it. Baseline: none, hciconfig errors 0.
- **Mainline already runs at 3.69 Mbaud** (`MAX_BAUD_RATE 3692300`), not slower as the plan
  assumed.
- **RX garbled during inquiry** (Review Focus 3): with runtime PM `auto`, a scan found 0 devices,
  fe 4->16, pe 2->10, brk 1->2, 7x `Frame reassembly failed (-84)`, `Malformed HCI Event: 0x22`,
  and the controller then wedged (`Inquiry Cancel` timeout, `power off` failed) until a
  re-probe. With `serial0-0/power/control` = `on`: 5 devices, **0 new errors**; reproduced both
  ways. Cause: `nokia_bluetooth_runtime_resume/suspend` toggle *flow control* (a termios change:
  OMAP3 clears the RX FIFO, EFR access) each time the chip raises/lowers host-wakeup, i.e. while
  it sends. Not DMA (unchanged between the two runs). The spec's Stage 2 row "RTS-only toggling
  while the chip may send" is pulled into Stage 1; the H4 resync row (a lost event wedges the
  controller) is the next candidate.
- With `power/control=on` as a workaround: **Goal 1 passed** (scan, pair, trust, connect to the
  PC; the PC offered A2DP/HFP; `Bonded: no` to look at). **Review Focus 1/4 passed**: 10 power
  cycles, every power off 494-964 ms, all scanning after; 5 rfkill cycles and a re-probe
  powered and scanning; no new errors. **Review Focus 2 passed**: without `ti1273_le.bin` the
  error names it (-2), no fallback, `power on` fails in 315 ms; restored + re-probe = powered.
- `host/bt-peer.py`: agent, gatt, hog, rfcomm checked as user, nap by the owner under sudo;
  BlueZ accepts the HoG service. Host obexd needs Arch's `bluez-obex` (not installed yet).

**2026-12-17 22:16-22:23 (hardware, v17 into Debian): Bluetooth baseline (BT plan Task 2).**
- Log `build/hw/bt-20261217-2215/` (gitignored: holds the BD address). About 7 min on v17,
  `systemctl poweroff` at 22:23.
- Live NFS root updated in place (Task 1's packages via apt, user `n9`, `/etc/locale.conf`,
  WirePlumber no-seat conf, linger): `systemctl --user is-active pipewire wireplumber` as `n9`
  = active, active. The `/etc/default/locale` pam_env warning is gone (only before the update).
- **Chip: `Negotiation received: baud=417:clk=38400:manu=49:vers=209` = ver_id 0xd1** (the LE
  part, as the reference port's N9). On 7.4 `hci_nokia` is its own module: reload with
  `modprobe -r hci_nokia; modprobe hci_nokia dyndbg=+p` (`hci_uart` alone is "in use").
- Plain `nokia/ti1273.bin`: download completes, then `Opcode 0x0c03 failed: -110` (HCI Reset
  never answered). LE file under the plain name: reset answers, then
  `unexpected cc 0x201c length: 5 < 9` / `Opcode 0x201c failed: -38` (LE Read Supported States
  short). Both as the reference port found: Task 3's two patches are needed.
- **`/proc/tty/driver/serial` does not exist on v17** (ENOENT), so `bt-test.sh snap` has no
  fe/pe/oe line yet; to check at the start of Task 4 (`/proc/tty/drivers`), then fix the snap.
- Earlier rootfs tarballs packed every file as root:root (fixed in `build-rootfs.sh`); the live
  root keeps those flattened owners until the next `FORCE=1` install.
