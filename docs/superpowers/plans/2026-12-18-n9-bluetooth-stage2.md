# N9 Bluetooth Stage 2 Implementation Plan (robustness)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The N9's Bluetooth recovers from a wedged chip without user action. LE `pair` works
against devices that ask for security first. A stress run at 3.69 Mbaud shows zero line and
frame errors. The Bluetooth patches are ready for the owner to sign and send upstream.

**Architecture:** Recovery follows the in-tree `btnxpuart` pattern. On a command timeout,
`hdev->reset` calls `hci_reset_dev()`, which injects a Hardware Error event. The `hdev->hw_error`
hook then sets `HCI_SETUP`, so the core's `hci_error_reset()` close + open re-runs `nokia_setup()`.
That resets the chip by GPIO and reloads the firmware. Finding 1 is debugged from a
dynamic-debug capture and fixed in the kernel, or written up for BlueZ if the fault is in
userspace. The stress test is a host-side script that drives the phone over SSH.

**Tech Stack:** Linux v7.4-rc7 in `external/linux` (branch `n9`, exported to `kernel/patches/`),
the Debian 13 build container (`scripts/dev.sh`), BlueZ 5.82 + PipeWire on the phone's NFS root,
busybox `devmem` (in the rootfs; `CONFIG_DEVMEM=y`, `STRICT_DEVMEM` off).

**Spec:** `docs/superpowers/specs/2026-12-17-n9-bluetooth-design.md` (Stage 2 section and
success criterion 3). **Owner decisions, 2026-12-18**, which extend the spec:
- Stage 2 scope: automatic wedge recovery, Finding 1 (LE `pair` vs a Security Request), the
  stress test, and the reference-port fixes only where a hardware log shows their symptom.
- Test the owner's BLE-only clicker.
- Prepare the upstream series (nothing gets sent).
- Stage 3 (power) is deferred to the suspend phase.

Ruled out by Stage 1's logs (HANDOFF, Bluetooth Stage 1 summary):
- UART2 without DMA: A2DP and 3 MB OBEX were clean with DMA on.
- A separate 3.69 Mbaud opt-in: mainline `nokia_setup()` already switches to
  `MAX_BAUD_RATE` 3692300.
- Both 8250_omap rows: one was already fixed in 7.4, the other is 0026.
- RTS-only toggling: 0027.

## Global Constraints

- RAM-boot only (`build/reference/wait-nolo.sh build/zImage-n9-vNN`); never write OneNAND or eMMC.
  Short supervised sessions with the owner present; `systemctl poweroff` right after. The display
  blanks itself (OLED rule).
- Firmware and BD addresses are never in the repo, in committed logs, or in `docs/HANDOFF.md`.
  Hardware logs go under `build/hw/bt-*/` (gitignored). Name devices by kind ("the owner's clicker").
- Don't break the N950 (TI1271) or the N900 (BCM2048). Commit messages say "Tested on the N9
  (ver_id 0xd1); N950/N900 untested".
- Our own code, the owner's authorship, no `Signed-off-by` (the owner adds it).
- New patches go after 0028. The LOCAL OneNAND patch stays last: 0030 after Task 1, 0031 if
  Task 3 adds a kernel patch.
- Every kernel change goes through these steps:
  - build: `scripts/dev.sh scripts/build-kernel.sh`
  - checks: `W=1` clean on the changed files; `scripts/checkpatch.pl --strict` clean except the
    missing `Signed-off-by`
  - re-export: `rm kernel/patches/*.patch; git -C external/linux format-patch --no-signature -o ../../kernel/patches $(cat kernel/BASE)`
  - `cp build/zImage-n9 build/zImage-n9-vNN; cp build/zImage-n9-rescue build/zImage-n9-vNN-rescue`
  - `scripts/build-rootfs.sh modules`
  - Kernels are v22 (Task 1) and v23 (Task 3, only if it changes the kernel).
- Every hardware step is bracketed by `scripts/bt-test.sh snap <label>`. Each step expects
  UART2 fe/pe/brk to stay at 0 and `hciconfig` errors to stay at 0, except where a step
  provokes a wedge on purpose.
- Pairing on the phone uses the fifo `bluetoothctl` agent and the `/root/*.sh` helpers (HANDOFF,
  session B entry); `pairable on` before pairing.

## Review Focus

1. **The first setup must still announce the controller.** Our `hw_error` hook sets `HCI_SETUP`.
   If `nokia_setup()` clears it on the first power-on as well (not only after a recovery),
   `hci_power_on()` never sends Index Added and bluetoothd never sees `hci0`. Expected: a cold
   boot shows the adapter in `bluetoothctl list`. Test: Task 2 step 1.
2. **No recovery loop during setup or init.** A command timeout while `HCI_INIT` is set (inside
   setup, or when setup fails on a dead chip) must not queue another reset. Expected: at most
   one recovery per wedge; a chip that stays dead ends with `hci0` down and one error, not a
   loop. Test: Task 2 step 4.
3. **mgmt state after a recovery.** Expected: `Powered: yes`, discovery works, and a bonded
   device reconnects with its stored key (no re-pairing). Test: Task 2 step 3.
4. **Recovery during an active link or A2DP stream.** Expected: the links drop, `hci0` comes
   back, the bonded device can reconnect, and PipeWire falls back without wedging. Test: Task 4
   step 5.
5. **Unloading while the chip is wedged (0028).** Expected: `modprobe -r hci_nokia` returns in
   under 5 s with no D-state task, and a re-probe brings `hci0` back. Test: Task 2 step 5.

---

### Task 1: Automatic recovery from a wedged chip (kernel v22)

**Files:**
- Modify: `external/linux/drivers/bluetooth/hci_nokia.c`
- Regenerate: `kernel/patches/` (new 0029, LOCAL becomes 0030)

**Interfaces:**
- Produces: patch `Bluetooth: hci_nokia: Recover from a controller that stopped answering`;
  `build/zImage-n9-v22`, `-v22-rescue`; v22 modules in `/srv/n9-rootfs`. Task 2 boots it.

- [ ] **Step 1: Implement the recovery in `hci_nokia.c`**
  - `static void nokia_hci_reset(struct hci_dev *hdev)`, installed as `hdev->reset`. It returns
    without acting if `test_bit(HCI_INIT, &hdev->flags)` or if a recovery is already pending.
    Otherwise it sets `NOKIA_RECOVERING` in a new `unsigned long flags` in `struct nokia_bt_dev`,
    logs `bt_dev_err(hdev, "controller not answering, resetting")` and calls `hci_reset_dev(hdev)`.
    The NCMD-timeout path already calls `hci_reset_dev()` itself.
  - `static void nokia_hw_error(struct hci_dev *hdev, u8 code)`, installed as `hdev->hw_error`.
    It logs the code and calls `hci_dev_set_flag(hdev, HCI_SETUP)`. It also sets
    `NOKIA_RECOVERING`, so a Hardware Error event that the chip itself sends recovers the same
    way.
  - Install both hooks in `nokia_setup()`, next to the existing `hci_set_quirk()` calls.
  - At the end of a successful `nokia_setup()`: `if (test_and_clear_bit(NOKIA_RECOVERING,
    &btdev->flags)) hci_dev_clear_flag(hdev, HCI_SETUP);`. **Only then** (Review Focus 1). On
    failure, leave both `NOKIA_RECOVERING` and `HCI_SETUP` set, so the next power-on re-runs
    setup. While `HCI_SETUP` is set, mgmt may refuse the index: the manual way back is
    `hciconfig hci0 up` or a re-probe. Task 2 step 4 checks which one works, and that goes in
    HANDOFF.
  - `nokia_bt_dev` is reached through `hci_get_drvdata(hdev)` → `struct hci_uart *` → `hu->priv`.
  - Commit message: the v20 wedge evidence (Create Connection 0x0405 tx timeout, RX silent, a
    manual re-probe recovered), the `btnxpuart` precedent, and "Tested on the N9 (ver_id 0xd1)"
    only after Task 2.

- [ ] **Step 2: Build and check**

Run: the Global Constraints build sequence with `vNN` = `v22`.
Expected: the build succeeds; `W=1` prints no new warnings for `hci_nokia.c`; checkpatch on the
new patch reports only the missing `Signed-off-by`; `ls kernel/patches | tail -2` shows 0029
(this patch) and 0030 (LOCAL).

- [ ] **Step 3: Commit**

```bash
git add kernel/patches && git commit -m "Kernel v22: hci_nokia recovers from a wedged chip"
```

### Task 2: Hardware session 1 (v22): recovery, 0028, Finding 1 capture

The owner is present, with the Keychron (LE) and the Samsung keyboard (classic, bonded).
Log directory: `BTLOG=build/hw/bt-<date>-s2a`.

**Interfaces:**
- Consumes: v22 from Task 1.
- Produces: the `finding1-*.log` dynamic-debug capture and a btmon snoop for Task 3. If
  recovery passes, a "Tested on" line goes into 0029 and into 0028.

- [ ] **Step 1: Boot and baseline**

Run: `build/reference/wait-nolo.sh build/zImage-n9-v22`. On the phone, start
`systemd-run --unit=btmon-cap btmon -w /root/btmon-s2a.snoop`. Then `scripts/bt-test.sh snap boot`.
Expected: `hci0` UP RUNNING; `bluetoothctl list` shows the controller (Review Focus 1); errors 0.

- [ ] **Step 2: Arm a synthetic wedge**

Hold UART2 active: `echo on > /sys/bus/serial/devices/serial0-0/power/control`, and check that
`/sys/bus/platform/devices/4806c000.serial/power/runtime_status` reads `active`. Never touch the
registers while it reads `suspended`: that is a bus fault.

The wedge itself: UART2's MCR is at `0x4806c010` (base `0x4806c000`, reg-shift 2). Read it with
`devmem 0x4806c010 8`, then write the value with bit 4 (LOOP) set and bit 1 (RTS) cleared. TX
then loops back inside the UART, and CTS reads low, so TX stalls the way it did in the v20
wedge. A later termios or mctrl write from the driver clears LOOP again.
Expected: the TX counter in `/proc/tty/driver/serial_8250` stops growing. If TX keeps growing,
ledger a ruling and use LOOP alone.

- [ ] **Step 3: Recovery with a bonded device**

With the Samsung keyboard connected, arm the wedge (step 2), then run `bluetoothctl scan on`.
Expected within 10 s of the wedge:
- `dmesg` shows `command 0x.... tx timeout`, `controller not answering, resetting`, a hardware
  error, and then the firmware loading again;
- `hci0` is UP RUNNING, with `Powered: yes` in `bluetoothctl show`;
- a scan finds devices;
- the keyboard reconnects on a key press without re-pairing, and `evtest` shows keys;
- `ps -eo stat,comm | grep '^D'` is empty.

Repeat twice. Afterwards set `power/control` back to `auto` and run a snap.

- [ ] **Step 4: A chip that stays dead (Review Focus 2)**

Arm the wedge. While recovery runs, keep LOOP set by re-writing MCR in a loop of
`while :; do devmem 0x4806c010 8 <val>; sleep 0.05; done`, running for 20 s.
Expected: one recovery attempt, then either `hci0` down with a setup error or a successful
recovery once the loop stops. Not expected: a stream of repeated "resetting" lines, or a hang.
After the loop ends, try `bluetoothctl power on`, then `hciconfig hci0 up`, then a re-probe.
Ledger the first one that brings `hci0` back with `Powered: yes`. If only the re-probe works,
ledger it as a known limit and keep going.

- [ ] **Step 5: Unload while wedged (0028, Review Focus 5)**

Arm the wedge and run `time modprobe -r hci_nokia` right away (before recovery can finish).
Expected: it returns in under 5 s; no D-state task. Then `modprobe hci_uart; modprobe hci_nokia`
brings `hci0` up. Add "Tested on the N9 (ver_id 0xd1)" to 0028's and 0029's commit messages
(`git -C external/linux rebase -i` is not allowed: use `git commit --fixup` + `GIT_SEQUENCE_EDITOR=:
git rebase --autosquash`), then re-export.

- [ ] **Step 6: Natural trigger, time-boxed to 10 min**

Repeat the v20 sequence: LE scan, LE connect to the dual-mode PC (`host/bt-peer.py gatt` on the
host), disconnect, then a BR/EDR connect to the PC. Do it 5 times.
Expected: either no wedge (ledger it), or a wedge that recovers on its own, with btmon capturing
it. Either way, save the btmon section.

- [ ] **Step 7: Finding 1 capture**

Enable dynamic debug:
`echo 'file net/bluetooth/smp.c +p; file net/bluetooth/mgmt.c +p; file net/bluetooth/hci_conn.c +p' > /sys/kernel/debug/dynamic_debug/control`.
Then `bluetoothctl remove` the Keychron, put it in pairing mode, `scan le`, `pair <addr>`. Save
`dmesg` to `$BTLOG/finding1-dmesg.log`, and the btmon slice.
Expected: the failure reproduces (`auth failed 0x05`). The log shows which early return in
`smp_conn_security()` / `hci_conn_security()` made `pair_device()` complete at once.
Re-bond the Keychron with the `connect` workaround. `systemctl poweroff`.

- [ ] **Step 8: Record**

Add a HANDOFF Current state entry (results per step) and the ledger lines. Commit
`docs/HANDOFF.md` and `kernel/patches`.

### Task 3: Finding 1, the cause and a fix (kernel v23 if the fix is in the kernel)

**Files:**
- Modify (if the cause is in the kernel): the file the capture points at, one of
  `external/linux/net/bluetooth/{smp.c,mgmt.c,hci_conn.c}`
- Create (if the cause is in BlueZ): `docs/upstream/bluez-le-pair-security-request.md`

**Interfaces:**
- Consumes: `$BTLOG/finding1-dmesg.log` and the btmon slice from Task 2 step 7.
- Produces: either patch 0030 (`Bluetooth: ...`, LOCAL becomes 0031) and v23 images, or the
  BlueZ write-up. Task 4 tests whichever exists.

- [ ] **Step 1: Find the cause**

Use superpowers:systematic-debugging. Map the capture onto the code path:
`pair_device()` (mgmt.c, `hci_conn_security(...) → cmd->cmd_complete(cmd, 0)`), then
`hci_conn_security()`, then `smp_conn_security()`. The early `return 1` candidates there are:
- `!conn` (`l2cap_data` not set yet);
- LE not enabled;
- `smp_sufficient_security()`.

If none of these fires, check BlueZ 5.82's handling of the remote's Security Request instead
(`device_confirm_passkey()` and `JustWorksRepairing`).

Expected: one named cause, with the log lines that prove it, in the ledger.

- [ ] **Step 2: Fix or write up**

- **Kernel cause:** the smallest change that makes `pair_device()` wait for the SMP result when
  pairing was started by the remote's Security Request. Then run the build sequence with `v23`;
  checkpatch and `W=1` clean; commit "Kernel v23: <subject>". Also check BlueZ's own
  `tools/mgmt-tester` case list for an LE "Pair Device" + Security Request case. If one exists,
  name it in the commit message as the regression check the owner can run.
- **BlueZ cause:** write `docs/upstream/bluez-le-pair-security-request.md`: the symptom, the
  btmon excerpt (addresses replaced by `XX:XX:...`), the code path, a proposed fix, and whether
  BlueZ master already has it. The workaround stays documented. Commit.

Expected: a commit either way.

### Task 4: Hardware session 2: clicker, Finding 1 check, stress

The owner is present with the BLE-only clicker, the Keychron, the Sony speaker, and the
MOMENTUM 4 (optional). Boot v23 if it exists, else v22. `BTLOG=build/hw/bt-<date>-s2b`.

**Files:**
- Create: `scripts/bt-stress.sh` (host-side; runs on the phone via `scripts/bt-test.sh`'s SSH line)

**Interfaces:**
- Consumes: v22/v23; Task 3's fix or write-up.
- Produces: `$BTLOG/stress-*.log`; the per-row evidence that Task 5 rules on.

- [ ] **Step 1: Write `scripts/bt-stress.sh`**

Usage: `scripts/bt-stress.sh inquiry N | power N | obex SIZE_MB | all`. It writes
`$BTLOG/stress-<mode>.log` and runs a `scripts/bt-test.sh snap` before and after each mode.
- `inquiry N`: N rounds of `timeout 12 bluetoothctl --timeout 10 scan bredr`; it counts the
  rounds that saw at least one device.
- `power N`: N `bluetoothctl power off/on` cycles, timing each one and checking `Powered: yes`
  after.
- `obex SIZE_MB`: pushes a random file host → phone with `bt-peer.py obex-push` and phone →
  host with `bt-obex -p` as `n9`, comparing sha256 both ways.

The summary line is `stress <mode>: ok=<n> fail=<n> fe=<d> pe=<d> brk=<d> hcierr=<d>`, where
`d` is the difference between the snaps. Check it with `sh -n scripts/bt-stress.sh` and
`shellcheck scripts/bt-stress.sh`.
Expected: both are clean.

- [ ] **Step 2: Boot, then the BLE clicker**

Boot as in Task 2 step 1, with btmon running. Pair the clicker with plain `pair` (with the
Task 3 kernel fix) or with `/root/connpk.sh` (otherwise).
Expected: `Bonded: yes`, and an input device under `/dev/input` (`evtest` lists it).
- Each button produces events in `evtest`. Record the key codes: typically `KEY_VOLUMEUP` or
  `KEY_ENTER`, or a pointer for a presenter.
- After the clicker sleeps, a press reconnects it.

Record whether it sent a Security Request at connect, which would make it a second Finding 1
case.

- [ ] **Step 3: Finding 1 check**

This step runs only with a kernel fix. `remove` the Keychron, then `scan le` and `pair`.
Expected: `Bonded: yes` with no workaround; keys in `evtest`. If the fix was a BlueZ write-up,
ledger "not applicable".

- [ ] **Step 4: Stress (spec success criterion 3)**

Run `scripts/bt-stress.sh inquiry 100`, `power 12`, `obex 20`, then 10 min of A2DP to the Sony
speaker (`pw-play` in a loop as `n9`, the owner listens).
Expected: inquiry ok ≥ 95, power 12/12 with each cycle under 2 s, OBEX sha256 match both ways,
A2DP clean by ear; for every mode fe=pe=brk=hcierr=0.

- [ ] **Step 5: Recovery under load (Review Focus 4)**

During A2DP, arm the synthetic wedge (Task 2 step 2).
Expected: playback stops, `hci0` recovers within 10 s, and the speaker reconnects
(`bluetoothctl connect`) and plays again. No PipeWire or WirePlumber crash in
`journalctl --user`.

- [ ] **Step 6: Optional, MOMENTUM 4**

Retry pairing with Bluetooth off on the owner's other devices.
Expected: A2DP plays, or a recorded "Pairing Not Allowed" again (not blocking).

- [ ] **Step 7: Power off and record**

`systemctl poweroff`. Add a HANDOFF Current state entry and commit `scripts/bt-stress.sh` and
`docs/HANDOFF.md`.

### Task 5: Reference-port fixes, only where a log shows the symptom

**Interfaces:**
- Consumes: Task 2 and Task 4 logs.

- [ ] **Step 1: Rule on each row**

For each row below, ledger `Ruling: <row> — seen/not seen (<log line or "none">) — <cost>`:
- RX resync: "Frame reassembly failed" in dmesg, or a stalled frame after a wedge;
- flow control off before reset: a power-off or close over 2 s;
- finishing TX before power-off: a runtime PM usage-count underflow warning;
- a 100 ms TX-end timer: a TX throughput gap shown by OBEX at < 100 KB/s (Stage 1 measured
  ~105 KB/s);
- `serdev: ignore breaks`: `brk` counted outside a provoked wedge.

Expected: the ledger has 5 rulings.

- [ ] **Step 2: For each "seen" row, a patch**

Write the patch in `hci_nokia.c`, then run the build sequence (`v24`), boot, and repeat the
Task 4 mode that showed the symptom. Expected: the symptom gone, and errors 0. If every row
reads "not seen", this step is empty: ledger it and skip.

### Task 6: Upstream series, the SCO question, and the handoff

**Files:**
- Create: `kernel/upstream/bluetooth/` (cover letter + patches) and `kernel/upstream/serial/`
  (0026 alone)
- Modify: `docs/HANDOFF.md`

- [ ] **Step 1: The SCO-over-HCI check (spec non-goal note)**

From TI's WL127x/WL128x vendor command documentation, find whether a command routes SCO over
HCI instead of PCM (TI's `HCI_VS_Write_SCO_Configuration` family). Write the answer in two to
three lines into HANDOFF "Later phases" under audio, with the source.
Expected: a yes, a no, or "unknown", with a source.

- [ ] **Step 2: Build the series**

Bluetooth: 0023-0025, 0027-0029, plus Task 3/5 kernel patches, in this order:
- hci_sync core (0024) first;
- then hci_nokia firmware/quirk;
- then RX/PM;
- then drain + recovery.

Write them with `git format-patch --cover-letter --no-signature` from a temporary branch in
`external/linux` holding only those commits (`git cherry-pick`). Serial: 0026 alone. The
cover letter says what was tested on the N9, that the N950/N900 are untested, and credits
"found by zsavajji in rm696_mainline_port" where it applies. Run `scripts/get_maintainer.pl`
on each series and put its To/Cc list in the cover letter's header comments.
Expected: `scripts/checkpatch.pl --strict kernel/upstream/*/*.patch` reports only the missing
`Signed-off-by`; each series applies with `git am` on a clean `v7.4-rc7` worktree (or v7.4 if
released). Nothing is sent.

- [ ] **Step 3: HANDOFF**

Add to HANDOFF:
- the Stage 2 result table;
- the "Works on hardware" rows;
- Stage 3 marked as deferred to the suspend phase (owner, 2026-12-18);
- in Next steps: Bluetooth done, the owner signs + sends the series, and Wi-Fi next.

Commit.
