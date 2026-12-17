# N9 Bluetooth: design

Approved by the owner on 2026-12-17.

## Intent

Debian on our kernel gets full Bluetooth on the N9, everything the hardware allows, because the
target is a fully usable phone. Stock trixie user space (BlueZ 5), mainline drivers, and every
kernel patch written to go upstream. This follows the battery work (v17 charges from USB).

## Hardware and current state

- **Chip:** the Bluetooth core of the TI WL1273 (TI1273 firmware), on UART2 (`4806c000.serial`,
  8250_omap), Nokia's H4+ framing with hardware flow control. GPIOs: reset 26, host wakeup 101
  (chip to SoC), Bluetooth wakeup 37 (SoC to chip). Clock: `vctcxo`. The chip carries its own
  BD address.
- **Mainline already has it:** the `ti,wl1271-bluetooth-nokia` node in `omap3-n950-n9.dtsi`, and
  `hci_nokia` (serdev) probes on v17. The journal's only error is the missing
  `nokia/ti1273.bin`.
- **Config (v17):** `BT=m` with BR/EDR and LE, RFCOMM, BNEP, HIDP, `BT_HCIUART_NOKIA=m`,
  `SERIAL_DEV_BUS=y`, `CRYPTO_ECDH=m`, `RFKILL=m`. Missing: `UHID` (BlueZ needs it for LE HID
  keyboards and mice).
- **Firmware:** the harvest (`firmware/n9-20261216-200141/firmware-stock.tar.gz`,
  `lib/firmware/`) has `ti1273.bin`, `ti1273_le.bin` and `ti1273_prele.bin`. It is Nokia's: never
  committed or redistributed (`firmware/` is gitignored).
- **Audio path for calls:** SCO voice goes over PCM from the chip to McBSP4 (through the WL1273
  codec that the FM radio shares), not over HCI. That needs the audio phase.

## Prior art

The reference port (zsavajji/rm696_mainline_port, `docs/bluetooth.md`, kernel 6.18 with BlueZ 4)
has Bluetooth working at 3.69 Mbaud with UART idle. What it found, and what we take from it:

| Finding | For us |
|---|---|
| `hci_nokia` must pick firmware by chip version: 0xd1/0xf1 `ti1273_le.bin` (their N9), 0xe1 `ti1273_prele.bin`, others `ti1273.bin`. With the wrong file the chip never answers HCI reset. | Stage 1 |
| The LE firmware answers LE Read Supported States with 4 of 8 bytes and fails the whole init: `HCI_QUIRK_BROKEN_LE_STATES`. | Stage 1 |
| 8250_omap enabled auto-RTS only if RTS rose after flow control; `hci_nokia` does it the other way round, so the RX FIFO overran. | Stage 2 (Stage 1 if seen) |
| 8250_omap raised RTS before the EFR access through LCR 0xbf, so at 3.69 Mbaud the chip's first character was misframed. | Stage 2 |
| On OMAP3 each termios change clears the RX FIFO: toggle RTS alone, never flow control, while the chip may send. | Stage 2 |
| H4 has no resync: drop a frame stalled for 500 ms and stray bytes between packets; forget a partial frame at power-off. | Stage 2 |
| Flow control off before the chip goes into reset (else every close waited 30 s). | Stage 2 (Stage 1 if seen) |
| Let a transmission end before power-off (runtime PM underflow); end transmissions from a 100 ms timer, not a ~22 ms wait per burst. | Stage 2 |
| 3.69 Mbaud (`ti_baud`), about 3x the loopback throughput of 921600. | Stage 2 |
| UART2 without DMA (`/delete-property/ dmas`): RX DMA garbled bursts. | Stage 1 if seen, else Stage 2 |
| `serial: 8250: drop the TX runtime PM reference at shutdown` (mainline bug). | Stage 3 |
| RTS down and the serdev runtime PM reference released while the chip sleeps, so UART2 and CORE idle. | Stage 3 |
| `tty: serdev: ignore breaks`. | Stage 2 if seen |
| BT_SECURITY short form, scan mode without mgmt writes. | Not needed: BlueZ 4 only. |

Its commits are used as notes, credited in our commit messages ("Found by ... in the
rm696_mainline_port"); our code is written fresh on v7.4, with the owner's authorship.

## Test devices (owner, 2026-12-17)

- The owner has: a classic mouse and keyboard, headphones, a speaker, a PC with a Bluetooth
  adapter, and maybe an LE clicker (unconfirmed).
- **The PC's adapter is the scripted peer** (BlueZ on the host): OBEX both ways, PAN (the host
  serves NAP), RFCOMM, LE scanning and GATT (the host runs a GATT server, or advertises), and LE
  HID (an emulated HoG device on the host) if the clicker turns out not to be LE.
- **Owner present** for pairing the mouse, keyboard, headphones and speaker. HFP/HSP signalling is
  tested with the headphones if they have a microphone, else marked not tested.
- N950: available later; patches on shared paths stay "N950 untested" until then. The N900 is
  out of scope.

## Goals

1. `bluetoothctl` powers the adapter on, scans, pairs, trusts and connects, with stock trixie
   BlueZ 5, and it survives power off/on and rfkill cycles.
2. Every profile that runs over HCI works:
   - **HID:** a classic Bluetooth keyboard or mouse, and an LE (HoG) one.
   - **A2DP:** music to headphones or a speaker (PipeWire, software-only: no phone sound card
     is needed for the Bluetooth sink).
   - **OBEX:** file transfer both ways with another phone or a PC.
   - **PAN:** network over Bluetooth (the N9 as a client of a phone's or PC's NAP).
   - **Serial (RFCOMM):** a connection works (a smoke test, for DUN and similar).
   - **LE:** scanning and GATT client (e.g. `bluetoothctl` reading a device's services).
   - **HFP/HSP signalling:** the profile connects (needed later for calls).
3. Stock speed (3.69 Mbaud) with no receive errors under load.
4. UART2 runtime-suspended while Bluetooth is on and the chip sleeps (its CPU latency request
   dropped); no UART activity when it is off. CORE retention/OFF with Bluetooth on is checked in
   the later power phase (cpuidle and suspend are not brought up yet). *(Claude's call.)*
5. Every kernel patch upstreamable, sent once the owner adds `Signed-off-by`.

## Non-goals (this phase)

- **SCO voice (calls, headset microphone).** It goes through McBSP4 and the WL1273 codec, so
  it moves to the audio phase. During Stage 2, check one thing: whether the TI chip can route
  SCO over HCI with a vendor command. If it can, that is a possible audio-phase shortcut; note
  it, don't build it here.
- The FM radio (same chip, its own phase).
- Desktop integration (a GUI pairing agent): there is no UI yet.
- CORE OFF testing: suspend and OFF mode are their own phase; Stage 3 stops at idle/retention
  with UART2 suspended.

## Anti-goals

- Firmware or BD addresses in the repo, the logs that get committed, or anything published.
  Inquiry results, `rx_dump`-style logs and OBEX contents carry other people's addresses and
  data: those logs stay under `build/hw/` (gitignored).
- Patches that only work with the N9's firmware set and break the N950 or N900
  (`hci_nokia` also drives the N950's TI chip and the N900's BCM2048).
- Any write to OneNAND or eMMC (safety rules unchanged; RAM boot only).

## Approaches

1. **Staged on mainline** (chosen by the owner): bring-up first with the fewest patches, then
   speed and robustness, then power. Each stage ends with a hardware check, and each patch fixes
   something seen on hardware or something the reference port showed would fail.
2. **Port the reference port's whole Bluetooth set (~15 commits) at once.** Faster first light,
   but a large unreviewed stack with BlueZ 4-only parts, harder to tell what broke, and someone
   else's code, which upstream needs their Signed-off-by for.
3. **Mainline only, firmware file copied as `ti1273.bin`:** maybe zero patches. Rejected as a
   plan: the LE firmware still fails the init without the quirk, and the speed and power goals
   need kernel work anyway. (Stage 1 may still try the plain copy first, to see what mainline
   does on its own.)

## Design

### Stage 1: bring-up (v18)

- **Firmware on the NFS root:** a script step (e.g. `scripts/build-rootfs.sh firmware`)
  extracts the three `ti1273*` files from the harvest tarball into
  `$NFSROOT/usr/lib/firmware/nokia/`. Run locally, never committed.
- **`hci_nokia`:** pick the firmware by the chip's negotiated `ver_id` (names as above, under
  `nokia/`, keeping `nokia/ti1273.bin` as the fallback so the N950 is unchanged); set
  `HCI_QUIRK_BROKEN_LE_STATES` for the LE firmware. The `ver_id` the N9 reports is logged on
  hardware first, not taken from the reference port.
- **Config (`n9.config`):** `UHID=m` (or y). Any other option the profile tests show missing.
- **Rootfs:** add `bluez`, `bluez-obexd`, `pipewire`, `wireplumber`, `pipewire-audio` (with
  `libspa-0.2-bluetooth`), and whatever PAN needs (BlueZ's `network` API via a small tool or
  NetworkManager: the builder's call, stated in the plan). Fix the `/etc/default/locale`
  warning while touching the overlay.
- **Hardware check:** `bluetoothctl` power on, scan, pair, connect. Then each goal-2 profile with
  the owner's devices, at 921600. Record `hciconfig` error counts and
  `/proc/tty/driver/serial` (fe/pe/oe) before and after.

### Stage 2: speed and robustness (v19+)

- 8250_omap: auto-RTS regardless of the order of RTS and flow control; RTS raised after the EFR
  write. Both are mainline bugs, fixes go to linux-serial.
- `hci_nokia`: RTS-only toggling while the chip may send; flow control off before reset; RX
  resync (stalled-frame timeout, stray-byte drop, forget partial frames at power-off); finish TX
  before power-off; the timer-based end of transmission.
- UART2 DMA off in the N9 DT if RX DMA garbles bursts on our kernel too.
- 3.69 Mbaud for the TI1271 path, **opt-in for the N9 only** (e.g. a DT property, or
  `max-speed` on the N9's node), so the N950's path keeps 921600 unless someone tests it there.
  *(Claude's call: the owner's N950 is tested much later, if at all in this phase.)*
- **Hardware check:** a loopback or sustained-transfer test (A2DP streaming and an OBEX file of a
  few MB), many inquiries, 10+ power cycles: zero line and frame errors.

### Stage 3: power

- `serial: 8250: drop the TX runtime PM reference at shutdown`.
- `hci_nokia`: RTS down and the serdev runtime PM reference released while the chip sleeps;
  resume on host wakeup, then raise RTS.
- **Hardware check:** Bluetooth off: UART2 `runtime_status` suspended. On and idle: suspended
  between bursts, `/dev/cpu_dma_latency` request dropped; a transfer still clean.

### Process

- **One plan, Stage 1 firm, Stages 2-3 as outlines** that are re-planned from Stage 1's
  hardware logs (which fixes land early, DMA, misframing at speed). *(Claude's call.)*
- Patches touching shared paths (`hci_nokia`, 8250_omap) say in their upstream notes what was
  tested on which device; N950/N900 untested unless the owner tests them.

- Kernel builds continue the numbering (v18 for Stage 1). RAM boot only, short supervised
  sessions, display blanks itself (OLED burn-in rule).
- Patches go after 0022 and before the LOCAL 0023, which stays last.
- Each stage's hardware results go into `docs/HANDOFF.md`.

## Left to the builder

- Patch split and naming, and how 3.69 Mbaud is selected.
- Whether Stage 2 fixes land early because Stage 1 hardware shows the bug.
- The test script(s) (in the spirit of `scripts/charge-test.sh`) and the PAN tooling.
