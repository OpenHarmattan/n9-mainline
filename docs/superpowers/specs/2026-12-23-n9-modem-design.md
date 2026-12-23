# N9 modem, part 1: power, SIM, SMS and mobile data

2026-12-23. Direction discussed with the owner; **this document awaits the owner's approval**. Nothing is built yet.

## Intent

Make the N9's cellular side work on our Debian, as part of getting the whole N9 working before anything goes upstream
(Claude's reading of the why). Call sound is part 2, with its own design.

## Behaviour

- **Off at boot.** The modem starts only on command and can be switched off again, so idle current does not rise.
- **SIM:** the owner types the PIN. Nothing guesses, stores or logs it. Without a SIM, power and identification still work.
- **Network:** 2G only is selected, because the owner's area has 2G and no 3G.
- **SMS:** send and receive.
- **Mobile data:** off until the owner enables it, roaming off. 2G data is slow (GPRS/EDGE) and may pause during a call.
- **Calls:** should ring, connect and hang up both ways, silently. Not yet known whether the modem keeps a call up without a
  speech link; if it does not, calls move to part 2.

## Not now

Call sound, Bluetooth call audio, a phone UI, starting the modem at boot, waking from suspend, 3G, GPS, upstream submission.

## Constraints

- All safety rules of HANDOFF.md hold: RAM boot only, eMMC read-only, OneNAND read-only.
- **Never flash the modem or write its calibration data.** `CONFIG_HSI_CHAR` (used by Nokia's flasher) stays off, and
  `cmt_apeslpx` (the flash mode line) is only ever low.
- **Private data:** IMEI, IMSI, ICCID, phone numbers, SMS text, APN credentials and PIN are masked before a log reaches
  `build/hw/`, and never committed. oFono names its state directory after the IMSI; it stays in the NFS root. oFono's ISI trace
  stays off unless needed, and its output is treated as private.
- At most one PIN attempt per command, and none when fewer than 3 attempts are left. PUK entry is not implemented.
- Test calls and SMS go only to numbers the owner types. Never an emergency number.
- The root file system is on NFS over USB: mobile data must not take over the default route in tests.
- Radio tests with the battery at 50 % or more, as 2G transmits in strong current bursts.
- Patches in mainline style, no AI co-author tags on kernel patches. Owner tests take about a minute each.

## What is there (from the sources, not tested on our kernel)

- **Hardware link:** SSI port 1 at 96 Mbit/s. `cmt_en` GPIO 23, `cmt_rst_rq` 88, `cmt_apeslpx` 93, reset indication 34, wake 151.
  The N9 DT already describes all of it.
- **Drivers:** `omap_ssi`, `ssi_protocol` and `phonet` are built as modules. `nokia-modem` and `cmt_speech`, which it depends on,
  are not enabled. With its default `pm=1`, `nokia-modem` takes the three lines, drives them low (modem off) and exports them.
- **Our patch 0045** holds `cmt_en` low with a hog and conflicts with `nokia-modem`.
- **Reference port (6.18, `external/rm696_mainline_port/docs/modem.md`):** with a SIM, registration and mobile data worked and a
  call was placed, sound not checked. SMS and incoming calls not tried. All with Harmattan's daemons, not oFono.
- **oFono 2.16-5 (Debian 13, armhf)** has the `n900` driver and ISI support built in. Its udev rule matches Phonet interfaces on
  HSI. It wants the lines under `/dev/cmt/`. With no `cmt_bsi` line it picks "RAPU type 2": `cmt_rst_rq` and `cmt_en` low, 20 ms,
  both high. That is the sequence the reference port took from Nokia's `sscd` for the N9. No report of oFono on an N9 was found.
- oFono leaves the modem off until asked, but **attaches to packet data by default** the first time it sees a SIM. That opens no
  data connection.

### Reference port fixes

| Fix | Here |
|---|---|
| `pep_sock_accept()` does not pull the pipe header, mobile data times out | **Take.** Same bug in our tree, and oFono accepts pipes the same way |
| Spurious SSI error is not acknowledged and loops until a panic | **Take**, as protection |
| SSI divisor written while the port is suspended | **Take**, small; only triggers when the L3 clock changes |
| Stale SSI status after CORE OFF | Later, with OFF mode |
| `cmt_speech` peer reset and write wait, SSI pads around clock changes | Part 2 |
| `phonet_gid`, `/proc/interrupts` format, netlink dump, `PN_COMMGR` routing | Not needed: for Harmattan's daemons. oFono runs as root and does not bind `PN_COMMGR` |
| Power-on retry in the kernel | Not needed: oFono power cycles the modem and retries |

## Approaches

- **A. Mainline drivers plus Debian's oFono (recommended).** Little new code, standard D-Bus interface for a later UI.
  Risk: its N9 use is untested, so ISI differences between the N900 and N9 modems may need oFono patches.
- **B. Harmattan's `csd` and `sscd`.** Known to work on the reference port, but closed, tied to Harmattan's libraries and
  security framework, and needs the compatibility patches above.
- **C. ModemManager.** Debian's default elsewhere, but its package does not list ISI support. A new plugin would be a project of its own.

## Design

- **Kernel:** drop 0045, enable `CMT_SPEECH` and `NOKIA_MODEM` as modules, add the three fixes above as separate patches.
  `nokia-modem` loads at boot and turns off the modem that NOLO left on. The rescue image has no such module, so there the modem
  must still be switched off another way.
- **Root file system:** Debian's `ofono`, and a udev or tmpfiles rule that links the exported lines under `/dev/cmt/`.
- **Tool:** `scripts/modem-test.sh` with a Python D-Bus client on the phone, like the other test scripts. Modes: `probe`, `cycle`,
  `idle`, `sim`, `network`, `sms`, `data`, `call`, `off`. It masks private data at the source, reads the PIN without echo, and
  turns packet data off as soon as oFono offers the setting. Every mode ends with the modem off unless `--keep` is given.
- **Data test:** a route to one test address through the `gprs` interface, then a small download and clean-up.

## How we know it works

1. **After boot, no SIM:** the modem is off and dark idle current matches v45a within the measurement noise.
2. **No SIM:** the modem answers and identifies itself; ten power cycles and a module reload pass with no new kernel errors.
3. **SIM:** PIN accepted, the network registers on 2G, and the signal strength is plausible.
4. **SMS:** one each way with the right text, the received one also after the phone has been idle for several minutes.
5. **Data:** nothing before it is enabled; then a small download over `gprs0` succeeds, with USB networking undisturbed.
6. **Calls:** one each way connects and ends cleanly, silently. If not, the reason is recorded and it moves to part 2.
7. **Current** is recorded for modem on without network, registered and idle, and off again. No target yet: off must return to
   the starting level.
8. **Regressions:** quick audio, Wi-Fi and Bluetooth checks with the modem registered.

Steps 1 and 2 come before the SIM goes in. Each step passes before the next one starts.

## Open questions the work will answer

- Does oFono's N900 code match the N9 modem's ISI versions?
- Does the SSI link survive our CORE retention, and does it keep the SoC from idling?
- Does turning the phone off leave the modem off?

## Left to the builder

Patch split, names, kernel version number, how the rescue image keeps the modem off, udev or tmpfiles, log format.
