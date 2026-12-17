# N9 Bluetooth Implementation Plan (Stage 1 firm, Stages 2-3 outlined)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Debian on our kernel brings the N9's WL1273 Bluetooth up with stock trixie BlueZ 5,
and every profile that runs over HCI works with the owner's devices and the host as a scripted
peer (Stage 1, kernel v18).

**Architecture:** Mainline `hci_nokia` (serdev on UART2) already probes. Two upstreamable
`hci_nokia` patches choose the TI1273 firmware by the chip's version and mark the LE firmware's
broken LE Read Supported States. The NFS root gets the firmware (never committed), BlueZ,
PipeWire and a non-root user for user-session services. A host-side Python peer (`host/bt-peer.py`)
serves NAP, GATT, HoG, RFCOMM echo and OBEX receive. Stages 2 (speed, robustness) and 3 (power)
are outlines, re-planned from Stage 1's hardware logs.

**Tech Stack:** Linux v7.4-rc7 in `external/linux` (branch `n9`, exported to `kernel/patches/`),
the Debian 13 build container (`scripts/dev.sh`), mmdebstrap rootfs on the NFS root, BlueZ 5 +
PipeWire/WirePlumber 0.5 on the phone, BlueZ 5.88 + python-dbus + python-gobject on the Arch host.

**Spec:** `docs/superpowers/specs/2026-12-17-n9-bluetooth-design.md`

## Global Constraints

- RAM-boot only (`build/reference/wait-nolo.sh build/zImage-n9-vNN`); never write OneNAND or eMMC.
  Short supervised sessions, owner present; `systemctl poweroff` right after. The display blanks
  itself (OLED rule): don't keep it lit.
- Firmware and BD addresses never in the repo, in committed logs, or in `docs/HANDOFF.md`.
  Hardware logs go under `build/hw/bt-*/` (gitignored). Inquiry results, OBEX contents and
  `rx_dump`-style logs stay there. In the handoff, name devices by kind ("the owner's keyboard").
- Firmware names: `nokia/ti1273.bin` (fallback, unchanged), `nokia/ti1273_le.bin`,
  `nokia/ti1273_prele.bin`. Chip version → file: 0xd1/0xf1 → `_le`, 0xe1 → `_prele`, other → plain
  (Nokia's `hci_h4p`). Confirmed against the `ver_id` that Task 2 logs, not taken on trust.
- Don't break the N950 (TI1271 with other `ver_id`s) or the N900 (BCM2048): their paths and file
  names stay as they are. Commit messages say "Tested on the N9 (ver_id 0x..); N950/N900 untested".
- Our own code, the owner's authorship, no `Signed-off-by` (the owner adds it). Credit as
  "Found by zsavajji in rm696_mainline_port" and "as Nokia's hci_h4p" where it applies.
- Patches go after 0022; the LOCAL OneNAND patch stays last (0025 after this plan).
- Every kernel change: `scripts/dev.sh scripts/build-kernel.sh`; `scripts/checkpatch.pl --strict`
  on each new patch clean except the missing `Signed-off-by`; re-export
  (`rm kernel/patches/*.patch; git -C external/linux format-patch --no-signature -o ../../kernel/patches $(cat kernel/BASE)`);
  `cp build/zImage-n9 build/zImage-n9-v18`, `cp build/zImage-n9-rescue build/zImage-n9-v18-rescue`;
  `scripts/build-rootfs.sh modules`.
- Stage 1 runs at whatever line rate mainline's setup picks; no speed change in Stage 1.

## Review Focus

1. **Power cycles and re-probes.** bluetoothd powers the adapter on while setup still runs, and a
   failed power-on can leave `HCI_SETUP` set for the whole boot (the reference port saw both).
   Expected: 10 `bluetoothctl power off/on` cycles, 5 `rfkill block/unblock bluetooth` cycles
   and one driver re-probe each end with the adapter powered and scanning. Test: Task 4 step 4.
2. **A missing version-specific firmware file** (e.g. an N950 or another N9 whose rootfs has only
   `ti1273.bin`). Expected: a clear `dev_err` naming `nokia/ti1273_le.bin`, power-on fails at once,
   no hang, and restoring the file works without a reboot (re-probe). Never a silent fallback to the
   plain file (with it the chip never answers the reset). Test: Task 4 step 5.
3. **Receive errors in bursts** (EIR inquiry results, A2DP, OBEX). Expected: `fe`/`pe`/`oe` for
   UART2 in `/proc/tty/driver/serial` and the `hciconfig` RX errors stay at the baseline. Test:
   `scripts/bt-test.sh snap` before and after every hardware step in Tasks 4-5. Nonzero → pull the
   Stage 2 receive fixes forward (allowed by the spec).
4. **Power-off hanging on a chip in reset** (flow control still on, ~30 s per close in the
   reference port). Expected: `bluetoothctl power off` returns in under 2 s. Test: timed in Task 4
   step 4; slower → pull "flow control off before reset" forward.
5. **The N950/N900 paths.** Expected: `modinfo hci_uart` lists all four firmware files, and a
   `ver_id` outside {0xd1, 0xf1, 0xe1} still asks for `nokia/ti1273.bin`, without the quirk. Test:
   Task 3 step 2 (code check) and step 5 (`modinfo`).

---

### Task 1: Rootfs for Bluetooth (firmware step, packages, user, WirePlumber, locale, test script)

**Files:**
- Modify: `scripts/build-rootfs.sh` (new `firmware` step, which `install` and `all` also run;
  `--include`; user `n9` in `inner-customize`)
- Create: `rootfs/overlay/etc/locale.conf` (`LANG=C.UTF-8`; fixes the `/etc/default/locale`
  symlink warning)
- Create: `rootfs/overlay/etc/wireplumber/wireplumber.conf.d/80-n9-bluez-no-seat.conf`
  (`wireplumber.profiles = { main = { monitor.bluez.seat-monitoring = disabled } }`: the phone
  has only SSH sessions, no active seat)
- Create: `scripts/bt-test.sh`

**Interfaces:**
- Produces: `scripts/build-rootfs.sh firmware`: extracts `lib/firmware/ti1273*.bin` from
  `${FWTAR:-firmware/n9-20261216-200141/firmware-stock.tar.gz}` into
  `$NFSROOT/usr/lib/firmware/nokia/`, root-owned, 0644, in the privileged container like
  `modules`. Missing tarball: exit 1 for `firmware`, a warning only in `install`.
- Produces: user `n9` (uid 1000, groups `bluetooth,audio`, password locked, the same
  `build/authorized_keys`, lingering: `/var/lib/systemd/linger/n9`), so `systemd --user` runs
  PipeWire, WirePlumber and obexd (their user units skip root). SSH as `n9@192.168.2.15`.
- Produces: packages `bluez bluez-obexd bluez-tools pipewire wireplumber pipewire-audio
  libspa-0.2-bluetooth dbus-user-session libpam-systemd rfkill evtest`. PAN and OBEX clients on
  the phone are `bt-network` and `bt-obex` from `bluez-tools`: they stay running, which BlueZ
  needs (a connection dies with its D-Bus caller, so `busctl` can't hold one). PAN addresses are
  static (phone 10.77.0.2/24, host 10.77.0.1/24), no DHCP.
- Produces: `scripts/bt-test.sh snap [label]`: appends to `$LOG/snap.log` the time, `uname -r`,
  `hciconfig -a hci0`, the `1:` line of `/proc/tty/driver/serial`, UART2's `runtime_status`
  (`/sys/bus/platform/devices/4806c000.serial/power/`), `rfkill list bluetooth`, and the last 30
  lines of `dmesg | grep -i -E 'nokia|hci0|bluetooth|Frame reassembly'`.
  `scripts/bt-test.sh shell [label]` runs stdin on the phone as root, teeing to `$LOG/<label>.log`.
  SSH options as in `scripts/charge-test.sh`. `$LOG` = `$BTLOG`, else the newest `build/hw/bt-*`
  from today, else a new `build/hw/bt-<date>-<time>/`.

- [ ] **Step 1:** Write the `firmware` step, the package list, the user creation, the two overlay
  files and `scripts/bt-test.sh`.
- [ ] **Step 2:** `scripts/build-rootfs.sh firmware`. Expected: `ls -l
  /srv/n9-rootfs/usr/lib/firmware/nokia/` shows the three files, root-owned.
- [ ] **Step 3:** A fresh build, without touching the live root: `scripts/build-rootfs.sh build`;
  `tar tf build/rootfs/trixie-armhf.tar | grep -E 'etc/locale.conf|80-n9-bluez|linger/n9|usr/sbin/bluetoothd|usr/bin/bt-network|usr/bin/hciconfig|usr/bin/rfcomm'`
  lists all seven. A package trixie lacks: mmdebstrap fails naming it; drop it, note the
  replacement in this plan.
- [ ] **Step 4: Commit** `scripts/build-rootfs.sh`, `scripts/bt-test.sh` and the overlay files.

### Task 2: Live root update and a mainline baseline (v17, no kernel change)

**Files:**
- Modify: `docs/HANDOFF.md` (findings)

- [ ] **Step 1: Boot v17** (`build/reference/wait-nolo.sh build/zImage-n9-v17`). Update the live
  NFS root to match Task 1 (no rebuild: keeps the phone's state): `apt install` the Task 1
  packages, create user `n9` with the same commands as the customize hook, copy the two overlay
  files in, `loginctl enable-linger n9` (starts the user's `systemd --user`). Expected: `ssh n9@192.168.2.15 systemctl --user is-active pipewire wireplumber`
  prints `active` twice.
- [ ] **Step 2: Plain file.** `scripts/bt-test.sh snap baseline`; then as root
  `systemctl stop bluetooth; modprobe -r hci_uart; modprobe hci_uart dyndbg='file hci_nokia.c +p'`.
  A newly registered adapter powers on once by itself (setup runs, then auto-off), so no tool is
  needed. Wait 15 s, `snap plain`. Record the `Negotiation received: ... vers=` value and how far
  setup gets with `nokia/ti1273.bin`.
- [ ] **Step 3: LE file under the plain name** (`/usr/lib/firmware/updates/` wins over
  `/usr/lib/firmware/`): copy `nokia/ti1273_le.bin` to `/usr/lib/firmware/updates/nokia/ti1273.bin`,
  reload as in step 2, `snap le-as-plain`. Expected per the reference port: the firmware loads, the
  HCI reset answers, init fails at LE Read Supported States. `rm -r /usr/lib/firmware/updates`,
  `systemctl start bluetooth`, `systemctl poweroff`.
- [ ] **Step 4:** If `vers` is not 0xd1 or 0xf1, stop and bring the log to the owner before Task 3.
  Otherwise record in `docs/HANDOFF.md` the version, the two outcomes, the live root update and
  whether the `/etc/default/locale` warning is gone. Commit.

### Task 3: hci_nokia firmware by chip version and the LE-states quirk (v18)

**Files:**
- Modify: `external/linux/drivers/bluetooth/hci_nokia.c`
- Modify: `kernel/n9.config` (`CONFIG_UHID=m`, comment: BlueZ's HoG needs it)
- Export: `kernel/patches/0023-…`, `0024-…`; LOCAL becomes `0025-…`

**Interfaces:**
- Consumes: `btdev->ver_id` (set by `nokia_recv_negotiation_packet()`), Task 2's version.
- Produces: `#define FIRMWARE_TI1271_LE "nokia/ti1273_le.bin"`, `#define FIRMWARE_TI1271_PRELE
  "nokia/ti1273_prele.bin"`, `MODULE_FIRMWARE()` for both; adapter `hci0` that finishes setup.

- [ ] **Step 1: Patch 0023 "Bluetooth: hci_nokia: Load the TI1273 firmware by chip version".** In
  `nokia_setup_fw()`, for `NOKIA_ID_TI1271` choose the name by `ver_id` as in Global Constraints;
  BCM2048 and the default TI case unchanged. Commit message: why (with the wrong file the chip
  never answers HCI reset after the download, seen in Task 2), the mapping's source (Nokia's
  `hci_h4p`), the credit, the testing line.
- [ ] **Step 2:** Read the diff against Review Focus 5: an unknown `ver_id` still gets
  `FIRMWARE_TI1271`; the `FIRMWARE_BCM2048` path is untouched.
- [ ] **Step 3: Patch 0024 "Bluetooth: hci_nokia: Mark the TI1273 LE firmware's LE states as broken".**
  In `nokia_setup()`, after the firmware is sent, `hci_set_quirk(hu->hdev,
  HCI_QUIRK_BROKEN_LE_STATES)` only when the LE firmware was loaded (keep a bool in
  `struct nokia_bt_dev`, set in `nokia_setup_fw()`). Message: the firmware answers LE Read
  Supported States with 4 of 8 bytes and the whole init fails (Task 2 step 3), credit, testing line.
- [ ] **Step 4: Build v18** per Global Constraints. Expected: no new warnings for `hci_nokia.c`
  with `W=1` (`make … W=1 drivers/bluetooth/hci_nokia.o` in the container); `scripts/check-config.sh`
  passes with `CONFIG_UHID=m`.
- [ ] **Step 5:** `modinfo build/modules/lib/modules/*/kernel/drivers/bluetooth/hci_uart.ko* | grep firmware`
  lists `nokia/bcmfw.bin`, `nokia/ti1273.bin`, `nokia/ti1273_le.bin`, `nokia/ti1273_prele.bin`.
- [ ] **Step 6: Commit** both patches on branch `n9`, re-export, commit `kernel/patches/` and
  `kernel/n9.config`.

### Task 4: Hardware bring-up on v18 (adapter, power cycles, the host as peer)

**Files:**
- Create: `host/bt-peer.py` (python3, dbus + GLib; one subcommand per role, each runs until
  Ctrl-C and cleans up)
- Modify: `docs/HANDOFF.md`

**Interfaces:**
- Produces: `host/bt-peer.py agent` (pairing agent, NoInputNoOutput, host discoverable and
  pairable for its lifetime); `nap` (root: bridge `n9bt0` 10.77.0.1/24,
  `NetworkServer1.Register("nap", "n9bt0")`, bridge removed on exit); `gatt` (LE advertisement
  with name `n9-peer`, one service with a readable characteristic whose value is `n9-gatt-ok`);
  `hog` (`gatt` plus a HID-over-GATT keyboard that types `n9` once a second after the phone
  subscribes); `rfcomm` (RFCOMM socket on channel 22 via Python's `AF_BLUETOOTH`, echoes lines);
  `obex-agent` (an `org.bluez.obex.Agent1` on the host's session obexd that accepts pushes into
  `build/hw/bt-obex-in/`); `obex-push ADDR FILE` (`Client1.CreateSession` with Target `opp`,
  `ObjectPush1.SendFile`, waits for the transfer to finish, exit 0 on `complete`). UUIDs: the service and characteristic UUIDs are fixed constants in
  the script, printed at start.

- [ ] **Step 1:** Write `host/bt-peer.py`. Off the phone, check each subcommand starts, registers
  and exits cleanly against the host adapter (`bluetoothctl show` while it runs:
  `Discoverable: yes` for `agent`; `ip addr show n9bt0` for `nap`; `Advertising` instances for
  `gatt`). If BlueZ refuses the HID service in `hog`, keep the subcommand out and say so in the
  handoff (LE HID then waits for a real LE device).
- [ ] **Step 2: Boot v18**, `scripts/bt-test.sh snap baseline`. Pass: `hci0` UP RUNNING, journal
  has no setup error, `dmesg` shows `nokia/ti1273_le.bin` loaded, `btmgmt info` lists LE.
- [ ] **Step 3: Goal 1.** Host: `host/bt-peer.py agent`. Phone (`n9@`): `bluetoothctl` power on,
  scan on (devices appear), pair, trust, connect to the host. `snap paired`.
- [ ] **Step 4: Review Focus 1 and 4.** 10× `time bluetoothctl power off` / `power on` with a
  scan after each; 5× `rfkill block bluetooth` / `unblock`; one re-probe via `unbind`/`bind` of
  `serial0-0`. Pass: every cycle ends powered and scanning, every power off < 2 s, `snap cycles`
  error counts unchanged.
- [ ] **Step 5: Review Focus 2.** Move `nokia/ti1273_le.bin` aside, re-probe: the error names the
  file, `power on` fails at once. Move it back, re-probe: powers on. `snap fwmissing`.
- [ ] **Step 6:** `systemctl poweroff`. HANDOFF: results, no addresses. Commit `host/bt-peer.py`
  and `docs/HANDOFF.md`.

### Task 5: Profiles (goal 2)

**Files:**
- Modify: `docs/HANDOFF.md` (a table: profile, peer kind, result, error counts)

Two sessions, each `snap` before and after every profile (Review Focus 3). Session A uses the
host only; session B needs the owner's devices.

- [ ] **Step 1: Session A, host peer.**
  - RFCOMM: host `bt-peer.py rfcomm`; phone `rfcomm connect /dev/rfcomm0 <host> 22 &`, write a
    line, read the echo.
  - PAN: host `sudo host/bt-peer.py nap`; phone `bt-network -c <host> nap &`,
    `ip addr add 10.77.0.2/24 dev bnep0`, `ping -c 20 10.77.0.1` (0 % loss).
  - OBEX phone→host: host `bt-peer.py obex-agent`; phone `bt-obex -p <host> <3 MB file>`; the
    host file's `sha256sum` matches. Host→phone: phone `bt-obex -s ~/obex-in &` (user `n9`: an agent
    that accepts), host `bt-peer.py obex-push <phone> <file>`. Checksums match.
  - LE scan and GATT client: host `bt-peer.py gatt`; phone `bluetoothctl scan le` finds
    `n9-peer`, `connect`, `gatt.select-attribute <char UUID>`, `gatt.read` → `n9-gatt-ok`.
  - LE HID (only if the owner's clicker is not LE): host `bt-peer.py hog`; phone pairs and
    connects; `evtest` on the new uhid input device shows the `n` and `9` key events.
- [ ] **Step 2: Session B, owner's devices** (as `n9@`, `bluetoothctl` default agent).
  - Classic keyboard and mouse: pair, trust, connect; `evtest` shows keys and motion.
  - A2DP: headphones, then the speaker: pair, connect; `wpctl status` lists the
    `bluez_output.*` sink; `pw-play` a 30 s WAV copied from the host; owner hears it clean.
    `snap` after: no new errors.
  - HFP/HSP signalling: with headphones that have a microphone, `wpctl status` shows the
    headset profile and switching to it succeeds; without one, mark "not tested".
  - The LE clicker, if it is LE: pair, `evtest` shows its key.
- [ ] **Step 3:** `systemctl poweroff`. Errors nonzero anywhere: note which profile and pull the
  matching Stage 2 fix into the Stage 2 plan. Fill the table in `docs/HANDOFF.md`, commit.

### Task 6: Handoff and the Stage 2 plan

- [ ] **Step 1:** HANDOFF "At a glance": Bluetooth row (v18), the Stage 1 table, what is open;
  "Next steps": Stage 2 with what Task 4-5 logs showed. Commit.
- [ ] **Step 2:** Re-plan Stage 2 from the outline below and the logs, with the owner, in a new
  plan file.

---

## Stage 2 outline (v19+): speed and robustness

Re-planned after Task 5. Each item a separate patch, each with a hardware reason.

- 8250_omap: keep auto-RTS when flow control comes after RTS; raise RTS after the EFR write
  (both mainline bugs, to linux-serial).
- `hci_nokia`: RTS-only toggling while the chip may send; flow control off before reset; RX
  resync (500 ms stalled-frame drop, stray bytes between packets, forget a partial frame at
  power-off); let TX end before power-off; end transmissions from a 100 ms timer.
- UART2 without DMA in the N9 DT if bursts garble.
- 3.69 Mbaud for the N9 only (DT opt-in), the N950 keeps its rate.
- `tty: serdev: ignore breaks` if seen.
- Check (don't build) whether the TI chip routes SCO over HCI by a vendor command.
- Hardware: A2DP streaming and a few-MB OBEX at the new rate, 100 inquiries, 10+ power cycles,
  zero line and frame errors.

## Stage 3 outline: power

- `serial: 8250: drop the TX runtime PM reference at shutdown`.
- `hci_nokia`: RTS down and the serdev runtime PM reference released while the chip sleeps;
  resume on host wakeup, then raise RTS.
- Hardware: Bluetooth off → UART2 `runtime_status` suspended; on and idle → suspended between
  bursts, `/dev/cpu_dma_latency` request dropped; a transfer still clean.
