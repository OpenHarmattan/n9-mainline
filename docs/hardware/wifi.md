# Wi-Fi

Moved from `docs/HANDOFF.md` on 2026-12-29, wording unchanged.

**Wi-Fi: done on v32 (2026-12-19, five sessions, branch `n9-wifi`, merged into `main`): 20 Mbit/s up, 22 down,
0 % ping loss, the first auth after a firmware boot is acked.**
**Start here:** Wi-Fi is finished; everything below is history. Next is item 0.
- Closed: first-auth no-ack (0038, 4a item 3); TX power reset to 0 dBm on idle changes (0036); runtime
  PM reference leak with an unset TX power (0037); slow download (BlueZ LE background scan, 4a item 2).
- Not measured: Wi-Fi during A2DP; 5 GHz connect; idle current at 20 dBm (the 161 mA was at 0 dBm).
- v32 was tested as modules on the running v31 image (the fix is modules only); `zImage-n9-v32` itself
  first booted in the keys session (0a), Wi-Fi not exercised there.
**History, in order:**
1. **Done (off the phone, 2026-12-19 ~14:30): findings and ranked hypotheses below.**
2. **Done (off the phone): the first-auth no-ack, hypothesis A below.**
3. **Done: no kernel build needed for the next session.** Every test below runs on v30 as it is:
   `scripts/wifi-test.sh` has two new single stages (not part of `all`), `rxdiag` and `authdbg`.
   `sh -n` passes and the helpers were tested offline (shellcheck is not installed). Not yet run on
   the phone.
4. **Done: diagnostic session 3 (2026-12-19 ~13:42-14:08 host time, v30,
   `build/hw/wifi-20261219-134323/`, hotspot on 2.4 GHz ch 1 this time, was ch 6).** Ran probe (pass),
   connect, authdbg, three hand-run auth tests, a TX power sweep, rxdiag. Results:
   - **Download not slow this time:** connect 8.02 Mbit/s down (5 retransmits in 20 s; session 2 had
     9-24/s), 5.33 up, 0/20 ping loss. rxdiag base 9.54, base2 10.2. **But the loss comes in bursts:**
     for a few minutes mid-session the phone lost 30-65 % of pings to the hotspot at every TX power,
     then 0/20 side by side with the PC (PC 0/20 throughout). Session 2's slow download was probably
     one of those stretches (channel 6, or whatever causes the bursts); not reproduced on demand.
   - **rxdiag (10 s iperf3 -R each):** base 9.54 / **coexoff 17.6** / **btblock 13.8** / nostbc 7.97 /
     noampdu 8.81 / noht 7.34 / base2 10.2 Mbit/s; 0 % ping loss in all. **Hypotheses 1 and 3 (RX
     aggregation, STBC): not supported.** Bluetooth coexistence (hypothesis 4) costs ~half the
     download even with no BT traffic (BlueZ only page-scanning). fw_stats: `rx_out_of_mem` ==
     `rx_dropped` grows 2000-5800 per run, roughly with throughput, `rx_fcs_err` 6500-16000,
     `isr_rx_mem_overflow`/`rx_hdr_overflow`/`aes_decrypt_fail` 0. With 0-17 TCP retransmits those
     drops are not our data (likely frames for other stations; no idle baseline taken), so
     hypothesis 2 (overruns) has no support either. `event_rx_pool`/`event_oom_late` look like
     shifted 16-bit fields, not counts.
   - **First-auth no-ack, with `debug_level` 0x1860/0x3860 (`dmesg-authdbg*.txt`, AP redacted):**
     *hypothesis A is wrong*: `REMAIN_ON_CHANNEL_COMPLETE_EVENT_ID` arrives ~1 ms before the first
     auth. Each auth gets `tx status ... failures 10 rate 0x15 status 0x3` (0x15 = 1 Mbit/s,
     status 3 = TX_RETRY_EXCEEDED): the firmware sent it 10x and heard no ack, 3 tries ~12 ms apart.
     The only firmware-command differences between the failed first and the working second attempt
     (`authdbg2`, supplicant restarted after the timeout so the retry is immediate): (1) **TX
     power**: at join `BSS_CHANGED_TXPOWER` sends `dot11_cur_tx_pwr 20` (ACX 0x3D, value x10);
     after the failure `wl1271_op_config` pushes `hw->conf.power_level`, **always 0 for this
     chanctx driver**, as `dot11_cur_tx_pwr 0`, and the second join sends nothing (bss txpower is still
     20, so mac80211 reports no `BSS_CHANGED_TXPOWER`), so **every working link so far ran at
     0 dBm**; (2) rate policy basic/full 0x3 vs 0x1 (both include 1 Mbit/s).
     `authdbg3`: fresh firmware boot, `iw set txpower fixed 0` before the supplicant: **no TX power
     ACX sent at all** (all values 0, no change) and the first auth still failed, so the firmware's
     *boot default* fails too; that default is unknown and may be as high as 20 dBm. **Untested:
     an explicit low value sent after the firmware boot (e.g. `fixed 100` = 1 dBm) before the
     first auth.** The sweep while associated (0-25 dBm, `txpower-sweep.txt`) fell in a lossy
     stretch: 30-65 % loss at every level, so it says nothing.
   - Second bug found either way: `wlcore` resets the firmware TX power to 0 dBm on every
     `op_config` call after an idle change (`wl12xx_config_vif` compares `hw->conf.power_level`,
     which mac80211 no longer maintains for chanctx drivers). So today's 8-17 Mbit/s were at 0 dBm.
   - `wl1271_op_config`/`BSS_CHANGED_TXPOWER` paths: `wlcore/main.c` ~3155-3192 and ~4698.
   - Script fix after the session: `authdbg` now redacts the AP MAC also when association fails
     (it used `iw link`, empty then).
4a. **Next, in order:**
   1. **Done (off the phone, 2026-12-19 ~14:45): Harmattan ran at 20 dBm too, so "20 dBm is too
      much for this radio" is unlikely; the TX power lead is weaker than it looked.** Sources: the
      Harmattan root in `backups/n9-20261216-200141/emmc/mmcblk0p2.img` (read with `debugfs`, no
      mount); `wl1271-cal`, `wlancond` and their disassembly copied to `build/wifi/harmattan/`
      (git-ignored, Nokia's binaries: never commit or publish).
      - **What stock sent:** gconf `/system/osso/connectivity/IAP/wlan_tx_power` defaults to **8**;
        `wlancond` maps 8 -> nl80211 2000 mBm (20 dBm), 4 -> 1000 (10 dBm), and 1300 (13 dBm) while
        a cellular call is up ("Reduced power level"). 2.6.32 mac80211 -> `conf->power_level` 20 ->
        Nokia's `wl1271_op_config` -> `dot11_cur_tx_pwr 200` to firmware 6.1. Same nominal level as
        our failing first auth, and stock got ~8 Mbit/s. The same request goes to `wlcore` as
        `dot11_cur_tx_pwr` = dBm x 10, 0-25 dBm accepted (both drivers, `acx.c`).
      - **Where the real ceiling is: the NVS.** FEM entry 0 is all zero; this phone uses entry 1
        (`tx_bip_fem_auto_detect` 0, manufacturer 1): per-rate limits normal `29 31 34 38 38 37`,
        extreme `22 29 30 32 36 37`; per-channel 11b all 80, OFDM all 80 except ch 13 = 36; BIP
        ref PD voltage 473, ref power 128. Read as TI's 0.5 dBm steps (inferred from TI INI files,
        not checked against a datasheet), the chip tops out at ~14.5-19 dBm per rate group, so a
        20 dBm request is capped by the NVS either way. The firmware 6.3 boot default for
        `DOT11_CUR_TX_PWR` stays unknown (no TI notes on hand); it is bounded by the same NVS limits.
      - **`wl1271-cal` also edits the NVS before pushing it, but not for us.** For RM-696 it clamps
        the per-channel limits of 2.4 GHz ch 1 and 11 (OFDM to 36, 11b to 96, both FEM entries;
        NVS offsets 566/576/580/590 and 632/642/646/656) and five 5 GHz edge channels, **only when
        the operator's country (MCC via CSD) is CA CO DO GD GT GU MX PA PR TW US UZ, or "00"** (no
        SIM/MCC: world domain). With a European SIM stock pushed the CAL NVS unchanged, which is what
        `scripts/wifi-nvs.py` gives us. Even when applied, OFDM 36 trims ~1 dB from ch 1/11. Not a
        suspect for the no-ack; recorded so nobody chases it again. `wl1271-cal` also pushes a
        regulatory domain from the MCC (we run with the world default).
      - (Before session 4, which ruled TX power out, item 2:) the TX power test in step 2 is still worth one pass (it is cheap), but expect it may not
        separate "power" from "first attempt after a firmware boot/channel tune". Next suspects if
        low power fails too: the 6.3 firmware's per-channel RF calibration on the first tune (stock
        6.1 joined with `JOIN_EVENT_COMPLETE` waits, mainline's role start doesn't wait), and the
        rate policy difference (basic 0x3 vs 0x1).
   2. **Done: session 4 (2026-12-19 ~16:00-16:20, v30, `build/hw/wifi-20261219-160139/`).** The slow
      state was there from the start (connect: 0.73 Mbit/s down, 12.4 up, 10 % ping loss); the PC
      lost 0 of 110 pings to the hotspot during both coexab and btab.
      - **Slow download: cause found, fixed.** All iperf3 -R, same association state, minutes apart:
        coex on/off/on 1.05 / **21.4** / 0.94 (`coexab`); BT on/rfkill-blocked/on 1.15 / **24.2** /
        1.15 with nothing connected (`btab`); page scan off 1.50, **LE scan off 25.9**, page scan on
        with LE scan off 25.9, restored 1.50 (`btscan.txt`). LE scan duty: 30/60 ms (kernel default)
        1.20 and 10 % ping loss, 30/320 ms 15.0, **11.25/1280 ms 25.9 and 0 %**. The scan runs only
        while a bonded auto-connect LE device is away, the likely reason earlier sessions varied.
        Fix: `rootfs/overlay/etc/bluetooth/main.conf`, `[LE] ScanIntervalAutoConnect=2048`,
        `ScanWindowAutoConnect=18`; btmon shows BlueZ using it, 23.9 Mbit/s after a bluetooth
        restart. Coex stays on (BT audio needs it). The Free3-R clicker still connects in a few
        seconds (owner). Not measured: Wi-Fi during A2DP.
      - **First auth: power and coex ruled out.** `txauth`, module reload before each: 2000 and 100
        mBm (ACX 20 and 1 seen in the log), each with coex on and off: 4/4 first auths no-ack (one run
        per variant; 1000/1500 and the repeats skipped since both ends failed). Retry ~3.5 s later is
        acked at once, same frame, rate 0x15 and channel. Between them: role stop, power ACX 0, two
        scans, role start with session 2. A scan before the first connect does not help.
      - **Bluetooth power key:** a Free3-R clicker press powered Debian off at 14:54 UTC. The old rule
        (`71-`, `TAG-="power-switch"`) never worked: it changes udev's database, but the event still
        carries CURRENT_TAGS. Now `rootfs/overlay/etc/udev/rules.d/70-power-switch.rules` overrides
        systemd's file and skips Bluetooth. Tested with a fake uhid power key
        (`build/uhidtest/uhidtest3.c`): logind watched it before, not after;
        confirmed with the real Free3-R (has KEY_POWER, no power-switch tag, not watched).
      - New `wifi-test.sh` stages: `txauth`, `coexab`, `btab`.
   3. **Done: first-auth no-ack found and fixed (session 5, `build/hw/wifi-20261219-162521/`, hotspot ch 1).**
      - **Cause:** the wl127x firmware (6.3.10.0.142) hears no acks in the first session after it boots,
        whichever role that is. Nokia's driver always ran `wl1271_dummy_join()` (BSSID
        `0b:ad:de:ad:be:ef`, reference tree `wl1271/main.c` 1264, 1430) before the real join, so stock
        never hit it. Why the firmware does this is not known.
      - **Proof** (`firstjoin` stage, experimental `wlcore.ko` from `kernel/debug/wlcore-first-join.patch`,
        one fresh firmware boot each): acked with a throwaway STA role 2/2 and device role 2/2; not acked in
        the control 0/2, with a 1 s wait after the role start 0/1, with only the session id starting at
        2 0/2. ELP is not it either (the `txauth` runs of session 4 kept the chip awake, 0037).
      - **Fix, 0038** `wifi: wlcore: Use up the first session of the wl127x firmware`: quirk
        `WLCORE_QUIRK_THROWAWAY_FIRST_ROLE`, only for chip id 127x PG20 (the only one tested), STA only.
      - 0036/0037: the TX power fixes; links now run at 20 dBm (capped by the NVS).
   4. **Done: pass session (same session, v32 modules).** `txauth` 3/3 `first=acked`; stress: link
      down/up 3 s twice, module reload 0 s twice, 0 % loss; iperf3 20.3 up / 22.1 down (v31: 21.0 /
      20.9; at 0 dBm it was 12 / 24-26); phone 0/20 pings lost, PC 0/40; no errors in dmesg.
**Off-phone findings (2026-12-19), what the code and the session-2 logs say:**
- **The 2.1 s RTT is not periodic stalls.** In `ping-phone-side-by-side.txt`, pings 1-5 answer
  together (RTT 2119, 1613, 1103, 593, 83 ms at 0.5 s spacing): one hold-up at the start, the
  length of two ARP retries, so neighbour resolution waiting on lost replies. After that: 2/60 lost,
  one 116 ms. Session 2's 1040 ms max at 1 s spacing fits the same pattern. **The problem is
  steady downlink frame loss, not latency.**
- **The loss is after the chip ACKs the frames, most likely.** iperf3 -R server side: cwnd stuck at
  2.83-7 KB (2-5 segments), 9-24 retransmits a second at ~90 data packets/s (~15-20 % of full-size
  frames lost), while the phone keeps receiving at MCS 7 65 Mbit/s at -42..-47 dBm. If the radio
  missed the frames, the hotspot would retry at the MAC level and its rate control would step down
  from MCS 7. Data loss that TCP sees, at a steady top rate, means frames were ACKed (or
  block-ACKed) and then lost in the firmware, the driver or mac80211's reorder buffer. Small ping
  frames lose less (3 %) than 1500-byte ones, which points the same way: larger bursts, aggregated.
- IRQ path is sound: GPIO 42 level-high gives a threaded oneshot IRQ (`wlcore/main.c` 6588-6609).
  The thread loops up to `WL1271_IRQ_MAX_LOOPS` while the firmware status shows work. A missed
  interrupt is not possible with a level IRQ and oneshot. ~220 IRQs/s at 1 Mbit/s is not load.
  SDIO 25 MHz 4-bit carries 11.7 Mbit/s up, so the bus is not the limit. wl12xx sets no
  RX-related quirk for wl127x (`wl12xx/main.c` 634-660); `rx_block_num` 70, 8 RX descriptors.
- **Nokia's `wl1271` (Harmattan, reference tree `drivers/net/wireless/ti/wl1271`) vs `wl12xx`:**
  same RX conf (`irq_timeout` 600, thresholds), same SG state (protective), same BA RX window (8,
  `max_rx_aggregation_subframes`), ampdu 8K/8 us. Differences: (1) mainline advertises **RX STBC**
  (`wl12xx_ht_cap`, `1 << IEEE80211_HT_CAP_RX_STBC_SHIFT`), Nokia only GF + SGI20; (2) mainline
  sends **FM coexistence** config at init (`wlcore/init.c` 347, `fm_coex.enable = true`), Nokia
  never did; (3) mainline's SG parameter table is the 6.3 one (different BT ACL windows);
  (4) Nokia's join waited for `JOIN_EVENT_COMPLETE` (`wl1271/cmd.c` 301), mainline's
  role start and ROC never wait (below); (5) Nokia's firmware 6.1 can refuse BA sessions
  (`BA_SESSION_RX_CONSTRAINT`). Whether Harmattan's 8 Mbit/s ran with RX aggregation is not
  known. The reference port measured power, never throughput, on `wlcore`; it left `wlcore` for
  idle current (NOTES.md "WLAN: Nokia's driver and stock's firmware"), not for speed.
- Leste 0060 has the same `&mmc3` node as ours (and as the reference port): nothing new for Wi-Fi.
- NVS/ref clock: DT `ref-clock-frequency = <38400000>` without xtal = `WL12XX_REFCLOCK_38` (2),
  matching the NVS's 0x02; the NVS is this phone's own CAL data, as stock used. Not a suspect.
- Bluetooth: `bluetooth.service` is enabled on the rootfs, so BlueZ powers the controller (page
  scan) whenever `hci_nokia` probes; the WL1271's soft-gemini coexistence is on by default.
**Ranked hypotheses for the slow download, each with its `rxdiag` variant** (**settled in session 4:
it was number 4, BT coexistence serving BlueZ's LE scan; 1-3 and 5 are not the cause. The "lost
after the ACK" reasoning above was wrong.**):
1. *RX aggregation (A-MPDU/BA) frames lost after the block-ACK*: firmware 6.3 on a PG 3.1 wl127x
   dropping frames from aggregates, or mac80211 dropping late frames as "older than the window"
   (not counted in `iw`'s rx drop misc). Test: `noht` (`disable_ht=1`: no aggregation at all,
   54 Mbit/s legacy) and `noampdu` (`ampdu_factor=0`, still aggregates). **Settled if** `noht`
   downloads several Mbit/s with few retransmits. Fix then: refuse RX BA sessions in `wl12xx`
   (a quirk, or `ba_support` off for wl127x), keeping HT rates.
2. *Chip RX memory overruns or decrypt failures*: `rxdiag` records fw_stats deltas for every
   variant (`rx_out_of_mem`, `rx_hdr_overflow`, `isr_rx_mem_overflow`, `event_rx_mem_empty`,
   `aes_decrypt_fail`, `rx_dropped`, `rx_fcs_err`, ...). Non-zero overflow counters point at the
   host draining too slowly (fix: `rx_block_num`/mem conf, IRQ thread priority);
   `aes_decrypt_fail` at the key or PN path.
3. *RX STBC*: the hotspot may send STBC to us because we advertise it; Nokia never did. Test:
   `nostbc` (`rx_stbc=0`). Fix then: drop the bit for wl127x.
4. *BT coexistence*: the chip yields air time to a powered Bluetooth controller. Less likely
   (air loss would pull the rate down), cheap to rule out: `coexoff` (`bt_coex_state` 0) and
   `btblock` (Bluetooth rfkill-blocked, coex on).
5. *FM coexistence config* changing the PLL: only testable with a module rebuild (`fm_coex.enable
   = false`); only if 1-4 are all negative.
`base` and `base2` bracket the run (same config before and after), so drift shows.
**Hypothesis A, the first-auth no-ack (WRONG, session 3: the ROC-complete event comes before the
auth, so waiting for it fixes nothing; kept for the code references).** mac80211 tells the driver the BSSID (`wlcore_set_bssid` ->
`wl12xx_cmd_role_start_sta`), then inserts the station (`wl12xx_update_sta_state` -> `wl12xx_roc`
on the STA role), then sends the auth frame (`net/mac80211/mlme.c` `ieee80211_prep_connection`
~9840-9851). `wl12xx_cmd_roc` returns once the command is accepted; the firmware raises
`REMAIN_ON_CHANNEL_COMPLETE_EVENT_ID` when it is actually on the channel, and wl12xx only calls
`wlcore_event_roc_complete()` for it, which acts only for a mac80211 remain-on-channel
(`wl->roc_vif`). `wl12xx_wait_for_event` implements only ROLE_STOP and PEER_REMOVE. `wlcore` has no
`mgd_prepare_tx`. So the auth goes out before the radio is on the channel. Nokia's driver waited
for `JOIN_EVENT_COMPLETE`. Why only the first attempt after a firmware boot: probably the first
tune on that channel after boot also calibrates, which takes longer than the 3 tries (~70 ms).
The 60-80 s gap after a reload is wpa_supplicant's temporary disable after the failed auth.
Test: `authdbg` logs, with timestamps, `cmd role start sta`, `cmd roc`, the
`REMAIN_ON_CHANNEL_COMPLETE_EVENT_ID` event, `send auth` and each `tx status ... failures N
status 0x..`. **Settled if** the auth TX statuses fail before the ROC-complete event. Fix then:
wait for `REMAIN_ON_CHANNEL_COMPLETE_EVENT_ID` in `wl12xx_roc` for the STA role (add it to
`wl12xx_wait_for_event`, ~1-2 s timeout), or implement `mgd_prepare_tx`.
5. Optional, in the pass session: 5 GHz connect (hotspot on a non-DFS 5 GHz channel 36-48, connect stage
   only; 802.11a, so up to 54 Mbit/s).
6. **Task 4 of the plan**, after the pass session: HANDOFF, whole-branch review, merge `n9-wifi`
   into `main` after the owner's OK. The owner may also choose to merge earlier, since Wi-Fi
   already works. The branch now also carries two rootfs fixes (BlueZ scan, power-switch rule).
Session details follow.
**Session 1 (~12:52-13:08, v30):**
Results in `build/hw/wifi-20261219-125225/` (`summary.txt`; stages run one by one, not `all`).
- probe: PG 3.1, fuse MAC present -> `wlan0` = `64:7b:d4:ef:de:01` (Nokia OUI; Review Focus 1 does not
  fire), firmware Rev 6.3.10.0.142, NVS in `updates/` = host's, wlan IRQ quiet with the link down.
- connect: owner's phone hotspot, WPA2-PSK only, 2.4 GHz ch 6 (2437 MHz), -49 dBm. First run: no
  association in 30 s, and the kernel log shows **no auth attempt at all** in that run; a debug run
  (`wpa_supplicant -dd -f /run/wpa.log`) then had one `authentication ... timed out` (3/3 tries in
  ~80 ms) followed by a clean auth/assoc/4-way handshake; the rerun of the stage associated in 3 s.
  DHCP ok; ping loss 10 % (2/20, one RTT 133 ms); later 30 pings each with power save on and off:
  6.7 % both, station dump `tx failed 0`, rx MCS 7 65 Mbit/s. iperf3 skipped (host not on the hotspot).
- stress: link down/up 15 s and 7 s, module reload 7 s and 8 s, all re-associated; the 100 % ping loss
  after reloads was the script (DHCP after the pings), fixed.
- idle (bq24153 high-impedance, owner's OK): 160.9 mA associated, 167.6 mA Wi-Fi unloaded: Wi-Fi idle
  cost is within noise (reference port's ~120 mA was likely the whole system, not Wi-Fi).
- scans also show 5 GHz BSSes (5500, 5580 MHz): this phone's NVS has `dual_mode_select = 1`, so
  `wlcore` enables 11a (802.11a only, no 11n on 5 GHz). **WPA3 is impossible**: `wlcore` drops
  AES-CMAC for every `wl12` family chip (`wlcore/main.c` ~2432), so no PMF, so no SAE; WPA2/WPA3
  transition networks work only with PMF optional on the AP.
- script bugs found and fixed (5bf59f4, not yet run on the phone): `ssh -n` (ssh ate the piped answer
  to the charger prompt), DHCP before pings after a reload, leak-check label contained `psk=`.
- `wpa_passphrase` config has no `ctrl_interface`, so `wpa_cli` cannot reach the supplicant; use `iw`
  or a `-dd -f /run/...` log. The host has Wi-Fi (`wlp8s0`) and could join the hotspot for iperf3
  and as a reference pinger.
**Session 2 (~13:14-13:35, `build/hw/wifi-20261219-131436/`, cold boot, `all --keep` with the
fixed script, host `wlp8s0` on the same hotspot):** probe pass; connect 14 s; ping 5 %; iperf3 up
11.7 Mbit/s, **down 1.15 Mbit/s**; down/up re-associated in 7 s both but pings 60 %/80 % lost;
**both reloads failed to associate in 30 s**; idle 184.9 mA associated, 169.0 mA off. Then by hand:
- side by side 60 pings to the hotspot: host 0 % (max 15 ms), phone 2/60 lost, RTT up to 2.1 s
  (`ping-{pc,phone}-side-by-side.txt`): **the loss is on the phone side**, not the hotspot;
- iperf3 -R 10 s: 944 Kbit/s PS on, 839 Kbit/s PS off, ~2200 wlan IRQs per run (IRQ 184, GPIO 42,
  Level); `mmc2` ios 25 MHz, 4-bit, legacy timing; CPU not saturated; rx MCS 7, -47 dBm avg;
- `dmesg-full.txt` (AP MAC redacted): **every link-up/reload starts with an auth that times out**,
  3 tries 12-30 ms apart (fast retries = TX status "no ack", not a missed response), the second
  attempt works; after a reload the next attempt came only after 60-80 s (supplicant rescan
  backoff), which is what failed the stress stage.
Owner asked whether it is just the old chip: not likely, Harmattan did ~1 MB/s on the same phone
and upload here is 10x download. Hypotheses to check **off the phone** first: RX/IRQ path in
`wlcore` (late interrupt -> 2 s RTT; level IRQ handling, `WLCORE_QUIRK_*`, SDIO block size/
`rx_mem_block`), firmware 6.3 vs Nokia's 6.1 with `wl1271`, board/NVS settings (ref clock in
general_params = 0x02, `clk_valid_on_wakeup`), what the reference port changed besides the idle
current, Leste's N9 WLAN patch 0060. First-auth no-ack may be the same root cause (first TX after
join before the channel/ROC settles). Then a short session; then Task 4 (review, merge with OK).
Before the session (kept for reference):
Design `docs/superpowers/specs/2026-12-19-n9-wifi-design.md`, plan `docs/superpowers/plans/2026-12-19-n9-wifi.md`;
ledger (rulings) in `.superpowers/sdd/2026-12-19-n9-wifi/progress.md` (git-ignored; delete after
the final review). Built: kernel **v30** (patch 0035, `CONFIG_WLCORE/WLCORE_SDIO/WL12XX=m` pinned;
dtbs_check no new warnings, checkpatch only Signed-off-by), `scripts/wifi-nvs.py` +
`scripts/test_wifi_nvs.py` (run `python3 -I scripts/test_wifi_nvs.py`; 8 pass), NFS root packages +
NVS in `updates/`, `scripts/wifi-test.sh [--keep] [probe|connect|stress|idle|all]`, `--summary DIR`.
**Next session (owner present, phone charged, USB on):** arm `scripts/wait-nolo.sh
build/zImage-n9-v30`, cold start, wait for SSH, `scripts/wifi-test.sh all` (~12 min). At the prompt the
owner runs on the phone, over their own SSH, `(umask 077; wpa_passphrase 'SSID' | grep -v '#psk'
>/run/n9-wifi.conf)` and types the password. The idle stage asks whether to put the bq24153 in
high-impedance mode (no charging) for the 6 min gauge measurement; with USB charging the gauge only
reads net charge current. Probe failure: save `dmesg`, power off, stop (no blind retries). Zero OUI
MAC: finish the other stages, fix later with `wifi-nvs.py --mac` (BD_ADDR + 1). After the session:
power off, stop the catcher, `grep -rl 'psk=' build/hw/wifi-*` empty, then plan Task 4 (HANDOFF,
whole-branch review, merge after the owner's OK). Rulings taken while building:
- config in `/run` (phone RAM), not `/etc/wpa_supplicant/`: the NFS root is the host's disk and
  `wpa_passphrase` writes the plaintext as a `#psk` comment; retyped each boot;
- the script starts `wpa_supplicant -B` itself; DHCP via busybox `udhcpc` with its own `/run` script:
  address only, no default route, no DNS (USB/NFS routing untouched);
- PG version (fuse MAC) logged by a reload with `wlcore debug_level=0x40004` + `dyndbg=+p`;
- plan fixes: host has no `dtc` (use `build/kernel/scripts/dtc/dtc`, grep `"ti,wl1271"` exactly:
  the Bluetooth node matches otherwise); pad comments shortened for checkpatch; stock
  `board-rm696-peripherals.c` is not under `external/`, pads cross-checked against a mainline board
  with the same six pads in mode 3; `build/dtcheck` needs `olddefconfig </dev/null` before
  `CHECK_DTBS` (syncconfig hangs otherwise).
Decisions (owner, 2026-12-19): mainline driver,
power measured and recorded only (tuning goes to the suspend phase), the owner types the Wi-Fi
password on the phone (`wpa_passphrase`), nothing of it on the host or in logs. Recon findings:
- the chip is on DT `&mmc3` (SDIO, pads mode 3; Harmattan called the host `mmc1`); mainline has
  only `vwlan_fixed` (GPIO 35) and `wlan_pins` (GPIO 42); the reference port's
  `omap3-n9.dts` lines 485-531 have the full node (1.8 V VWLAN, 70 ms startup, level-high IRQ);
- the reference port tried `wlcore` + linux-firmware 6.3 and measured **~120 mA idle** (stock ~10 mA),
  then switched to Nokia's out-of-tree `wl1271` (`arch/arm/configs/rm696.config`): expect high
  idle drain, record it;
- CAL (`backups/.../onenand/mtd1-config.nanddump`) has `wlan-nvs-t1` twice (versions 0 and 1,
  identical, at 0xf780 and 0x10800): header `ConF`, u8 hdr ver 2, u8 version, u16 flags, name[16],
  u32 len (912 = the size `wlcore` accepts), u32 data CRC, u32 header CRC (over bytes 0-31), data at
  +36; **CRC-32 reflected, init 0, no final xor** (not zlib's). It differs from stock's generic
  `wl1271-nvs.bin` in 385 bytes;
- **its MAC bytes are zero** (NVS 3-6, 10-11), so `wlcore` falls back to the chip's fuse MAC + 1,
  present only on WL127x PG >= 3.1; otherwise `wlan0` gets `00:00:00:00:00:01`. Fix if so: write
  BD_ADDR + 1 into the NVS (plan Review Focus 1). CAL's `WLAN_ID`/`BT_ID` entries are pointers in
  an index, not MAC addresses.
