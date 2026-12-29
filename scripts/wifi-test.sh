#!/bin/sh
# One short Wi-Fi session on Debian (kernel v30+, WL1271 on mmc2 = DT mmc3, mainline wlcore).
# Usage: scripts/wifi-test.sh [--keep] [probe|connect|stress|idle|all|rxdiag|authdbg|txauth|firstjoin|coexab|btab]   (default all)
#        scripts/wifi-test.sh --summary DIR      (off the phone: redo summary.txt from DIR/results.txt)
#   Boot the Debian image first (scripts/wait-nolo.sh build/zImage-n9) and wait for SSH.
#   A single stage leaves the phone running and appends to $OUT (default: a new build/hw/wifi-<time>/;
#   OUT=build/hw/wifi-... continues one). "all" blanks fb0 and powers off at the end, unless --keep.
#
# The Wi-Fi password never reaches the host. The NFS root is on the host's disk, so the network
# config lives in the phone's RAM: the owner creates /run/n9-wifi.conf over their own SSH (prompted
# below). This script never reads, prints or copies that file to the host, nor anything under
# /etc/wpa_supplicant/, and keeps scan results and the SSID out of the logs (counts, lengths only).
# rxdiag derives variants of it on the phone only (/run/n9-wifi-<variant>.conf, one HT override line
# added, mode 600) and deletes them at its end.
#
# Stages, each appending to $OUT/notes.txt and KEY=value lines to $OUT/results.txt:
#   probe    boot messages; reload with wlcore debug_level PROBE|BOOT (chip id, PG version, fuse MAC);
#            wlan0's MAC; the NVS in updates/ vs build/wifi/wl127x-nvs.bin; firmware Rev (link up);
#            the wlan IRQ count over 10 s with the link down.
#   connect  owner writes /run/n9-wifi.conf; wpa_supplicant on wlan0; scan count; link (SSID as its
#            length); DHCP (udhcpc with our own script: address only, no default route, no DNS);
#            20 pings to the gateway; iperf3 both ways to this host if it is on the Wi-Fi subnet.
#   stress   link down/up twice, module reload twice; each re-associates within 30 s and pings 5x.
#   idle     battery gauge every 10 s: 3 min associated, then 3 min with wlan0 down and wl12xx
#            unloaded, fb0 blanked. With USB connected the gauge reads net charge current, so the
#            owner is asked whether to put the bq24153 in high-impedance mode for the measurement
#            (restored afterwards).
# Diagnostics (single stages after connect, same OUT; not part of "all"):
#   rxdiag   the slow download: per variant, the firmware's fw_stats before and after a 10 s
#            iperf3 -R (download Mbit/s, sender retransmits), then 30 pings at 0.2 s. Variants: base,
#            coexoff (bt_coex_state 0), btblock (Bluetooth rfkill-blocked), then reconnected with
#            nostbc (rx_stbc=0), noampdu (ampdu_factor=0: still aggregates, smaller), noht
#            (disable_ht=1: no A-MPDU, STBC or greenfield), base2 (the original config again).
#   firstjoin  the first-auth no-ack: experimental wlcore.ko variants (see the stage).
#   authdbg  the first-auth no-ack: reload with wlcore debug_level EVENT|TX|MAC80211|CMD, link up,
#            wpa_supplicant, log until associated (90 s), debug off, DHCP. AP MAC redacted.
# Everything lands in build/hw/wifi-<time>/. Last step: grep -rl 'psk=' $OUT must print nothing.
# shellcheck disable=SC2016  # single-quoted commands are meant to expand on the phone
set -eu
cd "$(dirname "$0")/.."

summary() {
    python3 -I - "$1" <<'EOF'
import os, sys
d = sys.argv[1]
r = {}
p = os.path.join(d, "results.txt")
if os.path.exists(p):
    for line in open(p, errors="replace"):
        k, sep, v = line.strip().partition("=")
        if sep:
            r[k] = v

def num(k):
    try:
        return float(r[k])
    except (KeyError, ValueError):
        return None

def line(name, verdict, detail=""):
    print(f"{name:28s} {verdict:4s} {detail}".rstrip())

def check(name, key, ok, detail=None):
    if key not in r:
        line(name, "n/a")
    elif r[key].startswith("skipped"):
        line(name, "skip", r[key])
    else:
        line(name, "pass" if ok(r[key]) else "FAIL", detail if detail is not None else r[key])

check("MAC (OUI non-zero)", "mac", lambda v: not v.startswith("00:00:00"))
check("PG version / fuse MAC", "pg", lambda v: "MAC is present" in v)
check("firmware", "fw_rev", lambda v: "6.3.10" in v)
check("NVS in updates/ = host's", "nvs_match", lambda v: v == "yes")
check("IRQ idle growth (link down)", "irq_idle_growth", lambda v: v == "0")
check("scan", "scan_bss", lambda v: v.isdigit() and int(v) > 0, f"{r.get('scan_bss')} BSS")
check("associated", "link", lambda v: v == "yes")
check("DHCP lease", "lease", lambda v: v != "none")
check("ping loss (20)", "ping_loss", lambda v: v == "0%")
for k in ("iperf_up", "iperf_down"):
    check(k, k, lambda v: v.endswith("bits/sec"))
for k in ("downup_1", "downup_2", "reload_1", "reload_2"):
    check("stress " + k, k, lambda v: v.startswith("ok"))
a, o = num("idle_assoc_ma"), num("idle_off_ma")
if a is None and o is None:
    line("idle current", "n/a")
else:
    line("idle current", "info",
         f"associated {a} mA, Wi-Fi off {o} mA, charger high-impedance: {r.get('idle_hz', '?')}"
         " (reference port ~120 mA with wlcore, stock ~10 mA)")
for k, v in r.items():
    if k.startswith(("rxdiag_", "authdbg_", "txauth_", "firstjoin_")):
        line(k, "info", v)
check("no psk in the logs", "psk_leak", lambda v: v == "none")
EOF
}

KEEP=0
case "${1:-}" in
--summary) summary "$2" | tee "$2/summary.txt"; exit ;;
--keep) KEEP=1; shift ;;
esac
STAGE=${1:-all}
case $STAGE in probe|connect|stress|idle|all|rxdiag|authdbg|txauth|firstjoin|coexab|btab) ;; *) sed -n 3,7p "$0" >&2; exit 1 ;; esac

SSH="ssh -n -o UserKnownHostsFile=build/reference/known_hosts_debian -o HostKeyAlias=n9-debian -o ConnectTimeout=5 root@192.168.2.15"
ph() { $SSH "$@"; }
$SSH true || { echo "no SSH to Debian on the phone (boot build/zImage-n9 first)" >&2; exit 1; }
ph 'test -d /sys/module/wlcore_sdio || modprobe wlcore_sdio' ||
    { echo "no wlcore_sdio on the phone (kernel v30 + its modules?)" >&2; exit 1; }

OUT=${OUT:-build/hw/wifi-$(date +%Y%m%d-%H%M%S)}
mkdir -p "$OUT"
log() { echo "$(date +%T) $*" | tee -a "$OUT/notes.txt"; }
ask() { printf '%s\n> ' "$1"; read -r a; echo "$(date +%T) Q: $1 A: $a" >>"$OUT/notes.txt"; }
res() { echo "$1=$2" >>"$OUT/results.txt"; log "result $1=$2"; }

HZ=""
DONE=0
cleanup() {
    [ -n "$HZ" ] && ph "echo 0 >$HZ" >/dev/null 2>&1 || true
    if [ $DONE = 0 ] && [ "$STAGE" = all ] && [ $KEEP = 0 ]; then
        echo "aborted: blanking and powering off" >&2
        ph 'echo 4 >/sys/class/graphics/fb0/blank; sleep 1; systemctl poweroff' >/dev/null 2>&1 || true
    fi
}
trap cleanup EXIT INT TERM

irq() { ph 'grep -i -e wl12 -e wlcore -e wl1271 /proc/interrupts' | awk '{print $2}' | head -1; }

# wpa_supplicant on wlan0 from the owner's /run/n9-wifi.conf or a variant $1 (never read here).
wpa_start() {
    c=${1:-/run/n9-wifi.conf}
    ph "test -s $c || exit 1
        [ -f /run/n9-wpa.pid ] && kill \"\$(cat /run/n9-wpa.pid)\" 2>/dev/null; sleep 1
        wpa_supplicant -B -i wlan0 -c $c -P /run/n9-wpa.pid >/dev/null"
}
# Wait up to $1 s for association; prints the seconds taken or "timeout".
wait_assoc() {
    ph "i=0; while [ \$i -lt $1 ]; do iw dev wlan0 link 2>/dev/null | grep -q '^Connected' && { echo \$i; exit; }
        sleep 1; i=\$((i+1)); done; echo timeout"
}
# DHCP on wlan0 with our own udhcpc script: the address only (no default route, no resolv.conf).
dhcp() {
    ph 'cat >/run/n9-udhcpc.sh <<"EOS"
#!/bin/sh
case $1 in
bound|renew) ip addr flush dev "$interface"; ip addr add "$ip/$mask" dev "$interface"
             echo "$ip $mask $router" >/run/n9-wifi-lease ;;
deconfig)    ip addr flush dev "$interface" ;;
esac
EOS
        chmod 755 /run/n9-udhcpc.sh; rm -f /run/n9-wifi-lease
        busybox udhcpc -i wlan0 -s /run/n9-udhcpc.sh -n -q -t 5 -T 3 >/dev/null 2>&1
        cat /run/n9-wifi-lease 2>/dev/null || echo none'
}
lost() { sed -n 's/.* \([0-9.]*%\) packet loss.*/\1/p' "$1"; }

stage_probe() {
    log "probe: boot messages"
    ph 'dmesg | grep -i -e wl1271 -e wl12xx -e wlcore -e "mmc2" -e sdio -e vwlan' >"$OUT/dmesg-boot.txt" 2>&1 || true
    tail -20 "$OUT/dmesg-boot.txt" | tee -a "$OUT/notes.txt"
    log "probe: reload with debug_level PROBE|BOOT"
    ph 'ip link set wlan0 down 2>/dev/null; modprobe -r wl12xx wlcore_sdio; sleep 1
        dmesg -C; modprobe wlcore debug_level=0x40004; modprobe wl12xx dyndbg=+p
        modprobe wlcore dyndbg=+p 2>/dev/null; modprobe wlcore_sdio; sleep 5
        dmesg; echo 0 >/sys/module/wlcore/parameters/debug_level' >"$OUT/dmesg-reload.txt" 2>&1 || true
    grep -i -e 'chip id' -e 'PG Ver' -e 'wlan0' -e error -e fail "$OUT/dmesg-reload.txt" | tee -a "$OUT/notes.txt" || true
    res pg "$(sed -n 's/.*\(PG Ver major = [0-9]* minor = [0-9]*, MAC [a-z ]*present\).*/\1/p' "$OUT/dmesg-reload.txt" | head -1)"
    ph 'ip -br link show wlan0' 2>&1 | tee -a "$OUT/notes.txt"
    res mac "$(ph 'cat /sys/class/net/wlan0/address' 2>/dev/null || echo none)"
    want=$(sha256sum build/wifi/wl127x-nvs.bin | cut -d' ' -f1)
    have=$(ph 'sha256sum /usr/lib/firmware/updates/ti-connectivity/wl127x-nvs.bin' | cut -d' ' -f1)
    [ "$want" = "$have" ] && res nvs_match yes || res nvs_match "no ($have)"
    log "probe: firmware (link up)"
    ph 'ip link set wlan0 up; sleep 3; dmesg | grep -i "firmware booted"; ip link set wlan0 down' \
        >"$OUT/fw.txt" 2>&1 || true
    cat "$OUT/fw.txt" | tee -a "$OUT/notes.txt"
    res fw_rev "$(sed -n 's/.*firmware booted (\(.*\))/\1/p' "$OUT/fw.txt" | head -1)"
    i0=$(irq); sleep 10; i1=$(irq)
    log "wlan IRQ, link down: $i0 -> $i1 over 10 s"
    res irq_idle_growth "$(( ${i1:-0} - ${i0:-0} ))"
}

stage_connect() {
    if ! ph 'test -s /run/n9-wifi.conf'; then
        ask "On the phone, over your own SSH (root@192.168.2.15), run:
    (umask 077; wpa_passphrase 'YOUR SSID' | grep -v '#psk' >/run/n9-wifi.conf)
and type the password at its prompt. /run is the phone's RAM: nothing reaches the NFS root.
Press Enter when done."
    fi
    ph 'test -s /run/n9-wifi.conf' || { log "no /run/n9-wifi.conf: stopping"; exit 1; }
    ph 'ip link set wlan0 up'; sleep 2
    res scan_bss "$(ph 'iw dev wlan0 scan 2>/dev/null | grep -c "^BSS "' || echo 0)"
    wpa_start || { log "wpa_supplicant failed"; exit 1; }
    t=$(wait_assoc 30)
    log "association: $t s"
    ph 'iw dev wlan0 link' 2>&1 | awk '/SSID:/ { sub(/SSID: .*/, "SSID: <" length($0) - 7 " chars>") } { print }' \
        | tee -a "$OUT/notes.txt"
    [ "$t" = timeout ] && { res link no; exit 1; }
    res link yes
    lease=$(dhcp)
    res lease "$lease"
    [ "$lease" = none ] && exit 1
    set -- $lease
    case $1 in 192.168.2.*) log "Wi-Fi lease $1 is in the USB subnet: stopping"; exit 1 ;; esac
    echo "$1" >"$OUT/phone-ip"; echo "$3" >"$OUT/gateway"
    ph "ping -c 20 -I wlan0 $3" >"$OUT/ping.txt" 2>&1 || true
    tail -2 "$OUT/ping.txt" | tee -a "$OUT/notes.txt"
    res ping_loss "$(lost "$OUT/ping.txt")"
    # iperf3 to this host, if one of its addresses is on the phone's Wi-Fi subnet.
    host=$(python3 -I -c 'import ipaddress, sys
net = ipaddress.ip_network(sys.argv[1] + "/" + sys.argv[2], strict=False)
for a in sys.argv[3:]:
    if ipaddress.ip_address(a.split("/")[0]) in net:
        print(a.split("/")[0]); break' "$1" "$2" $(ip -4 -o addr show | awk '{print $4}'))
    echo "$host" >"$OUT/host-ip"
    if [ -z "$host" ]; then
        res iperf_up "skipped (host not on the Wi-Fi subnet)"; res iperf_down skipped
        return
    fi
    for dir in up down; do
        timeout 40 iperf3 -s -1 -B "$host" >"$OUT/iperf-server-$dir.txt" 2>&1 &
        sleep 1
        r=""; [ $dir = down ] && r=-R
        ph "iperf3 -c $host -B $1 -t 20 $r" >"$OUT/iperf-$dir.txt" 2>&1 || true
        wait || true
        res "iperf_$dir" "$(awk '/receiver/ { print $(NF-2), $(NF-1) }' "$OUT/iperf-$dir.txt" | tail -1)"
    done
}

# Re-association and 5 pings after a disruption.
recheck() {
    t=$(wait_assoc 30)
    [ "$t" = timeout ] && { res "$1" "fail (no association in 30 s)"; return; }
    gw=$(cat "$OUT/gateway" 2>/dev/null || echo none)
    ph "ping -c 5 -I wlan0 $gw" >"$OUT/ping-$1.txt" 2>&1 || true
    res "$1" "ok, associated in $t s, loss $(lost "$OUT/ping-$1.txt")"
}

stage_stress() {
    ph 'test -s /run/n9-wifi.conf' || { log "stress needs the connect stage first"; exit 1; }
    for n in 1 2; do
        log "stress: link down/up $n"
        ph 'ip link set wlan0 down; sleep 2; ip link set wlan0 up'
        recheck "downup_$n"
    done
    for n in 1 2; do
        log "stress: module reload $n"
        ph 'ip link set wlan0 down; modprobe -r wl12xx wlcore_sdio; sleep 1; modprobe wlcore_sdio
            i=0; while [ $i -lt 10 ] && ! [ -e /sys/class/net/wlan0 ]; do sleep 1; i=$((i+1)); done
            ip link set wlan0 up'
        wpa_start || true
        # The reload removed wlan0 and its address: renew the lease before the pings.
        t=$(wait_assoc 30)
        if [ "$t" != timeout ] && ! dhcp >/dev/null; then log "DHCP after reload $n failed"; fi
        recheck "reload_$n"
    done
}

gauge() {
    ph 'g=$(ls -d /sys/class/power_supply/bq27* | head -1)
        i=0; while [ $i -lt 18 ]; do echo "$(cut -d" " -f1 /proc/uptime) $(cat $g/current_now) $(cat $g/capacity)"
        sleep 10; i=$((i+1)); done' >"$OUT/idle-$1.txt" 2>&1 || true
    python3 -I -c 'import sys
v = [abs(int(l.split()[1])) / 1000 for l in open(sys.argv[1]) if len(l.split()) == 3]
print(round(sum(v) / len(v), 1) if v else "none")' "$OUT/idle-$1.txt"
}

stage_idle() {
    ph 'echo 4 >/sys/class/graphics/fb0/blank; true'
    hz=$(ph 'ls -d /sys/class/power_supply/bq2415*/high_impedance_enable 2>/dev/null | head -1' || true)
    usb=$(ph 'cat /sys/class/power_supply/twl5031-bcc-usb/online 2>/dev/null' || echo "?")
    log "idle: USB online=$usb, charger attribute ${hz:-none}"
    a=n
    if [ -n "$hz" ] && [ "$usb" = 1 ]; then
        ask "USB is charging the phone, so the gauge would read net charge current. Put the bq24153 in
high-impedance mode (no charging, the battery carries the load) for the 6 min measurement, restored
afterwards? [y/N]"
    fi
    if [ "$a" = y ] || [ "$a" = Y ]; then
        ph "echo 1 >$hz"; HZ=$hz; res idle_hz yes
    else
        res idle_hz "no (USB online=$usb)"
    fi
    log "idle: 3 min associated"
    res idle_assoc_ma "$(gauge assoc)"
    log "idle: 3 min with wlan0 down and wl12xx unloaded"
    ph '[ -f /run/n9-wpa.pid ] && kill "$(cat /run/n9-wpa.pid)" 2>/dev/null
        ip link set wlan0 down 2>/dev/null; modprobe -r wl12xx wlcore_sdio; true'
    res idle_off_ma "$(gauge off)"
    if [ -n "$HZ" ]; then ph "echo 0 >$HZ"; HZ=""; log "charger high-impedance off"; fi
}

# --- rxdiag: where are downlink frames lost? ---
FWS=/sys/kernel/debug/ieee80211/phy*/wlcore/wl12xx/fw_stats
fwstats() { ph "d=\$(ls -d $FWS | tail -1); cd \$d && grep -r . ." >"$OUT/fwstats-$1.txt" 2>&1 || true; }
# Selected counters' change between two fwstats files (raw values stay in the files).
fwdelta() {
    python3 -I - "$OUT/fwstats-$1.txt" "$OUT/fwstats-$2.txt" <<'EOF'
import sys
def load(p):
    d = {}
    for l in open(p, errors="replace"):
        k, sep, v = l.strip().partition(":")
        if sep:
            try:
                d[k.removeprefix("./")] = int(v, 0)
            except ValueError:
                pass
    return d
a, b = load(sys.argv[1]), load(sys.argv[2])
keys = ("rx_out_of_mem", "rx_hdr_overflow", "rx_hw_stuck", "rx_dropped", "rx_fcs_err",
        "rx_path_reset", "rx_reset_counter", "isr_rx_mem_overflow", "isr_rx_headers", "isr_irqs",
        "aes_decrypt_fail", "aes_decrypt_packets", "wep_decrypt_fail", "event_rx_mismatch",
        "event_rx_mem_empty", "event_rx_pool", "event_oom_late", "event_calibration",
        "dma_rx_errors", "pwr_ps_enter", "pwr_elp_enter", "mic_calc_failure")
print(" ".join(f"{k}={b[k] - a.get(k, 0):+d}" for k in keys if k in b) or "no fw_stats")
EOF
}
# One download measurement for variant $1.
rxrun() {
    ip=$(cat "$OUT/phone-ip"); host=$(cat "$OUT/host-ip"); gw=$(cat "$OUT/gateway")
    fwstats "$1-before"
    timeout 30 iperf3 -s -1 -B "$host" >"$OUT/rxdiag-$1-server.txt" 2>&1 &
    sleep 1
    ph "iperf3 -c $host -B $ip -t 10 -R" >"$OUT/rxdiag-$1-iperf.txt" 2>&1 || true
    wait || true
    fwstats "$1-after"
    ph "ping -c 30 -i 0.2 -I wlan0 $gw" >"$OUT/rxdiag-$1-ping.txt" 2>&1 || true
    ph 'iw dev wlan0 station dump; ip -s link show wlan0' >"$OUT/rxdiag-$1-sta.txt" 2>&1 || true
    res "rxdiag_${1}_down" "$(awk '/receiver/ { print $(NF-2), $(NF-1) }' "$OUT/rxdiag-$1-iperf.txt" | tail -1)"
    res "rxdiag_${1}_retr" "$(awk '/sender/ { print $(NF-1) }' "$OUT/rxdiag-$1-server.txt" | tail -1)"
    res "rxdiag_${1}_ping" "$(lost "$OUT/rxdiag-$1-ping.txt")"
    res "rxdiag_${1}_rxrate" "$(sed -n 's/^[[:space:]]*rx bitrate:[[:space:]]*//p' "$OUT/rxdiag-$1-sta.txt" | head -1)"
    res "rxdiag_${1}_fw" "$(fwdelta "$1-before" "$1-after")"
}
# Reconnect with config $2 for variant $1; 90 s covers wpa_supplicant's retry backoff.
reconnect() {
    wpa_start "$2" || { res "rxdiag_$1" "wpa_supplicant failed"; return 1; }
    t=$(wait_assoc 90)
    log "rxdiag $1: association $t s"
    [ "$t" = timeout ] && { res "rxdiag_$1" "no association in 90 s"; return 1; }
    lease=$(dhcp)
    [ "$lease" = none ] && { res "rxdiag_$1" "no DHCP lease"; return 1; }
    set -- $lease
    echo "$1" >"$OUT/phone-ip"
}
BTSOFT='for r in /sys/class/rfkill/rfkill*; do [ "$(cat $r/type)" = bluetooth ] && echo X >$r/soft; done; true'
COEX='$(ls /sys/bus/platform/devices/wl12xx*/bt_coex_state | head -1)'
stage_rxdiag() {
    for f in phone-ip host-ip gateway; do
        [ -s "$OUT/$f" ] || { log "rxdiag needs connect with the host on the hotspot (no $OUT/$f)"; exit 1; }
    done
    ph 'iw dev wlan0 link' | grep -q '^Connected' || { log "rxdiag: wlan0 not associated"; exit 1; }
    ph 'for v in "rx_stbc=0 nostbc" "ampdu_factor=0 noampdu" "disable_ht=1 noht"; do set -- $v
            (umask 077; sed "/^}/i $1" /run/n9-wifi.conf >/run/n9-wifi-$2.conf); done'
    ph "head -1 $COEX; systemctl is-active bluetooth; ls /sys/class/bluetooth
        for r in /sys/class/rfkill/rfkill*; do echo \"\$r \$(cat \$r/type) soft=\$(cat \$r/soft)\"; done
        head -1 /sys/kernel/debug/mmc2/ios" >"$OUT/rxdiag-state.txt" 2>&1 || true
    log "rxdiag state: $(tr '\n' ' ' <"$OUT/rxdiag-state.txt")"
    log "rxdiag: base"; rxrun base
    log "rxdiag: coexoff"; ph "echo 0 >$COEX"; sleep 1; rxrun coexoff; ph "echo 1 >$COEX"
    log "rxdiag: btblock"; ph "$(echo "$BTSOFT" | sed 's/X/1/')"; sleep 2; rxrun btblock
    ph "$(echo "$BTSOFT" | sed 's/X/0/')"
    for v in nostbc noampdu noht; do
        log "rxdiag: $v"
        reconnect "$v" "/run/n9-wifi-$v.conf" && rxrun "$v"
    done
    log "rxdiag: base2"
    reconnect base2 /run/n9-wifi.conf && rxrun base2
    ph 'rm -f /run/n9-wifi-nostbc.conf /run/n9-wifi-noampdu.conf /run/n9-wifi-noht.conf'
}

# --- authdbg: timing of join, ROC and the first auth frames after a firmware boot ---
stage_authdbg() {
    ph 'test -s /run/n9-wifi.conf' || { log "authdbg needs /run/n9-wifi.conf (connect stage)"; exit 1; }
    log "authdbg: reload with debug_level EVENT|TX|MAC80211|CMD"
    ph '[ -f /run/n9-wpa.pid ] && kill "$(cat /run/n9-wpa.pid)" 2>/dev/null; sleep 1
        ip link set wlan0 down 2>/dev/null; modprobe -r wl12xx wlcore_sdio; sleep 1; dmesg -C
        modprobe wlcore debug_level=0x1860 dyndbg=+p; modprobe wl12xx dyndbg=+p; modprobe wlcore_sdio
        i=0; while [ $i -lt 10 ] && ! [ -e /sys/class/net/wlan0 ]; do sleep 1; i=$((i+1)); done
        ip link set wlan0 up'
    wpa_start || { log "wpa_supplicant failed"; exit 1; }
    t=$(wait_assoc 90)
    log "authdbg: association $t s"
    sleep 2
    ph 'echo 0 >/sys/module/wlcore/parameters/debug_level; dmesg' >"$OUT/dmesg-authdbg.txt" 2>&1 || true
    ap=$(ph 'iw dev wlan0 link' | sed -n 's/^Connected to \([0-9a-f:]*\).*/\1/p')
    # not associated (auth timed out): take the AP from the kernel log instead
    [ -n "$ap" ] || ap=$(sed -n 's/.*authenticate with \([0-9a-f:]*\).*/\1/p' "$OUT/dmesg-authdbg.txt" | head -1)
    [ -n "$ap" ] && sed -i "s/$ap/<AP>/gI" "$OUT/dmesg-authdbg.txt"
    grep -i -e 'send auth' -e 'authenticat' -e 'cmd roc' -e 'cmd croc' -e 'REMAIN_ON_CHANNEL' -e 'role start' \
        -e 'changed_bssid' "$OUT/dmesg-authdbg.txt" | head -40 | tee -a "$OUT/notes.txt" || true
    res authdbg_assoc "$t"
    res authdbg_timeouts "$(grep -c 'authentication with .* timed out' "$OUT/dmesg-authdbg.txt" || true)"
    if [ "$t" != timeout ]; then res authdbg_lease "$(dhcp)"; fi
}

# --- txauth: is the first auth after a firmware boot acked at a given TX power? ---
# Per variant (TXP overrides the list; mBm, "c" = bt_coex_state 0 before the login): reload with debug
# EVENT|TX|MAC80211|CMD|ACX, iw set txpower fixed, wpa_supplicant, until the first auth is decided
# (max 25 s): acked if "authenticated" comes before any "timed out". The host pings the gateway
# meanwhile (side by side, lossy stretches).
stage_txauth() {
    ph 'test -s /run/n9-wifi.conf' || { log "txauth needs /run/n9-wifi.conf (connect stage)"; exit 1; }
    gw=$(cat "$OUT/gateway" 2>/dev/null || true)
    for v in ${TXP:-2000 2000c 100 100c 2000c 2000 100c 100}; do
        mbm=${v%c}; p=$(date +%H%M%S)-$v
        log "txauth $p mBm: reload with debug_level 0x3860"
        ph '[ -f /run/n9-wpa.pid ] && kill "$(cat /run/n9-wpa.pid)" 2>/dev/null; sleep 1
            ip link set wlan0 down 2>/dev/null; modprobe -r wl12xx wlcore_sdio; sleep 1; dmesg -C
            modprobe wlcore debug_level=0x3860 dyndbg=+p; modprobe wl12xx dyndbg=+p; modprobe wlcore_sdio
            i=0; while [ $i -lt 10 ] && ! [ -e /sys/class/net/wlan0 ]; do sleep 1; i=$((i+1)); done
            ip link set wlan0 up'
        ph "iw dev wlan0 set txpower fixed $mbm; iw dev wlan0 info | grep -i txpower" | tee -a "$OUT/notes.txt" || true
        [ "$v" = "$mbm" ] || ph "echo 0 >$COEX; echo coex \$(head -1 $COEX)" | tee -a "$OUT/notes.txt"
        [ -n "$gw" ] && { ping -c 25 -i 0.2 "$gw" >"$OUT/txauth-$p-hostping.txt" 2>&1 & }
        wpa_start || { log "wpa_supplicant failed"; exit 1; }
        ph 'i=0; while [ $i -lt 50 ]; do dmesg | grep -q -e ": authenticated" -e "authentication with .* timed out" && break
            sleep 0.5; i=$((i+1)); done; sleep 1'
        t=$(wait_assoc 3)
        ph 'echo 0 >/sys/module/wlcore/parameters/debug_level; dmesg' >"$OUT/dmesg-txauth-$p.txt" 2>&1 || true
        wait || true
        f="$OUT/dmesg-txauth-$p.txt"
        ap=$(sed -n 's/.*authenticate with \([0-9a-f:]*\).*/\1/p' "$f" | head -1)
        [ -n "$ap" ] && sed -i "s/$ap/<AP>/gI" "$f"
        first=$(grep -m1 -o -e 'authenticated' -e 'authentication with .* timed out' "$f" || true)
        case $first in authenticated) v=acked ;; '') v=none ;; *) v=no-ack ;; esac
        pw=$(grep -o 'dot11_cur_tx_pwr [0-9]*' "$f" | awk '{print $2}' | tr '\n' ',')
        grep -i -e 'send auth' -e 'authenticat' -e 'dot11_cur_tx_pwr' -e 'failures' "$f" | head -20 >>"$OUT/notes.txt" || true
        res "txauth_${p}" "first=$v assoc=$t pwr_acx=${pw:-none} hostloss=$(lost "$OUT/txauth-$p-hostping.txt" 2>/dev/null)"
    done
    # leave it usable for coexab: restart the supplicant if needed, then a lease
    [ "$(wait_assoc 1)" = timeout ] && wpa_start
    [ "$(wait_assoc 30)" = timeout ] && { log "txauth: not associated at the end"; return; }
    lease=$(dhcp); [ "$lease" != none ] && echo "${lease%% *}" >"$OUT/phone-ip"
    log "txauth: lease $lease"
}
# --- firstjoin: what makes the first auth after a firmware boot fail? (experiment) ---
# A record: the patch only fits kernel v31, and patch 0038 has fixed the problem since v32.
# Loads build/wifi/exp/wlcore.ko (kernel/debug/wlcore-first-join.patch) from the phone's RAM. Per variant
# mode:ms (FJ overrides the list): 0 control, 1 throwaway STA role first, 2 wait ms between the role
# start and the auth, 3 throwaway device role + ROC first. acked/no-ack as in txauth; first_tx and the
# later auths' "failures" are in the dmesg files. ~15-20 s per variant. Ends on the normal module.
stage_firstjoin() {
    ph 'test -s /run/n9-wifi.conf' || { log "firstjoin needs /run/n9-wifi.conf (connect stage)"; exit 1; }
    [ -s build/wifi/exp/wlcore.ko ] || { log "no build/wifi/exp/wlcore.ko: kernel v31 only, see kernel/debug/README.md"; exit 1; }
    ${SSH% -n *} -o UserKnownHostsFile=build/reference/known_hosts_debian -o HostKeyAlias=n9-debian \
        root@192.168.2.15 'cat >/run/wlcore-exp.ko' <build/wifi/exp/wlcore.ko
    gw=$(cat "$OUT/gateway" 2>/dev/null || true)
    for v in ${FJ:-0:0 1:0 3:0 2:1000}; do
        mode=${v%:*}; ms=${v#*:}; p=$(date +%H%M%S)-m$mode-$ms
        log "firstjoin $p"
        ph "[ -f /run/n9-wpa.pid ] && kill \"\$(cat /run/n9-wpa.pid)\" 2>/dev/null; sleep 1
            ip link set wlan0 down 2>/dev/null; modprobe -r wl12xx wlcore_sdio; modprobe -r wlcore 2>/dev/null
            sleep 1; dmesg -C; modprobe mac80211
            insmod /run/wlcore-exp.ko debug_level=0x3860 dyndbg=+p first_join=$mode first_join_ms=$ms || exit 1
            modprobe wl12xx dyndbg=+p; modprobe wlcore_sdio
            i=0; while [ \$i -lt 10 ] && ! [ -e /sys/class/net/wlan0 ]; do sleep 1; i=\$((i+1)); done
            ip link set wlan0 up" || { log "firstjoin: module load failed"; exit 1; }
        [ -n "$gw" ] && { ping -c 25 -i 0.2 "$gw" >"$OUT/firstjoin-$p-hostping.txt" 2>&1 & }
        wpa_start || { log "wpa_supplicant failed"; exit 1; }
        ph 'i=0; while [ $i -lt 50 ]; do dmesg | grep -q -e ": authenticated" -e "authentication with .* timed out" && break
            sleep 0.5; i=$((i+1)); done; sleep 1'
        t=$(wait_assoc 5)
        f="$OUT/dmesg-firstjoin-$p.txt"
        ph 'echo 0 >/sys/module/wlcore/parameters/debug_level; dmesg' >"$f" 2>&1 || true
        wait || true
        ap=$(sed -n 's/.*authenticate with \([0-9a-f:]*\).*/\1/p' "$f" | head -1)
        [ -n "$ap" ] && sed -i "s/$ap/<AP>/gI" "$f"
        first=$(grep -m1 -o -e ': authenticated' -e 'authentication with .* timed out' "$f" || true)
        case $first in ': authenticated') r=acked ;; '') r=none ;; *) r=no-ack ;; esac
        ran=$(grep -c 'first_join: ' "$f" || true)
        grep -i -e 'first_join' -e 'send auth' -e 'authenticat' -e 'dot11_cur_tx_pwr' -e 'failures' "$f" |
            head -20 >>"$OUT/notes.txt" || true
        res "firstjoin_$p" "first=$r assoc=$t exp_lines=$ran hostloss=$(lost "$OUT/firstjoin-$p-hostping.txt" 2>/dev/null)"
    done
    log "firstjoin: back to the installed module"
    ph 'kill "$(cat /run/n9-wpa.pid)" 2>/dev/null; sleep 1; ip link set wlan0 down
        modprobe -r wl12xx wlcore_sdio; modprobe -r wlcore 2>/dev/null; modprobe wlcore_sdio; modprobe wl12xx; sleep 2'
    wpa_start; [ "$(wait_assoc 90)" = timeout ] && { log "firstjoin: not associated at the end"; return; }
    lease=$(dhcp); [ "$lease" != none ] && echo "${lease%% *}" >"$OUT/phone-ip"
    log "firstjoin: lease $lease"
}

# --- coexab: download with Bluetooth coexistence on / off / on (after connect, host on the hotspot) ---
stage_coexab() {
    ph 'iw dev wlan0 link' | grep -q '^Connected' || { log "coexab: wlan0 not associated"; exit 1; }
    log "coexab: on1"; rxrun coexon1
    log "coexab: off"; ph "echo 0 >$COEX"; sleep 1; rxrun coexoff2; ph "echo 1 >$COEX"; sleep 1
    log "coexab: on2"; rxrun coexon2
}

# --- btab: coexistence on, Bluetooth on / rfkill-blocked / on ---
stage_btab() {
    ph 'iw dev wlan0 link' | grep -q '^Connected' || { log "btab: wlan0 not associated"; exit 1; }
    ph "echo 1 >$COEX"; sleep 1
    log "btab: on1"; rxrun bton1
    log "btab: blocked"; ph "$(echo "$BTSOFT" | sed 's/X/1/')"; sleep 2; rxrun btblocked
    ph "$(echo "$BTSOFT" | sed 's/X/0/')"; sleep 2
    log "btab: on2"; rxrun bton2
}

case $STAGE in
btab) stage_btab ;;
txauth) stage_txauth ;;
firstjoin) stage_firstjoin ;;
coexab) stage_coexab ;;
probe) stage_probe ;;
connect) stage_connect ;;
stress) stage_stress ;;
idle) stage_idle ;;
rxdiag) stage_rxdiag ;;
authdbg) stage_authdbg ;;
all) stage_probe; stage_connect; stage_stress; stage_idle ;;
esac

ph dmesg >"$OUT/dmesg-end.txt" 2>&1 || true
leak=$(grep -rl 'psk=' "$OUT" || true)
res psk_leak "${leak:-none}"
summary "$OUT" | tee "$OUT/summary.txt"
if [ "$STAGE" = all ] && [ $KEEP = 0 ]; then
    log "blanking and powering off"
    ph 'echo 4 >/sys/class/graphics/fb0/blank; sleep 1; systemctl poweroff' >/dev/null 2>&1 || true
fi
DONE=1
log "done: $OUT"
