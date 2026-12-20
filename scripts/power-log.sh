#!/bin/sh
# What does CORE retention save? Average battery current with the cable out (v35+, RESCUE image).
# Usage: scripts/power-log.sh start [SECONDS]   (default 120 per phase; then unplug the cable)
#        scripts/power-log.sh panel [SECONDS]   (default 25: panel dark, lit, dark, all states allowed)
#        scripts/power-log.sh ret [SECONDS]     (default 20: ret and noret only, twice each)
#        scripts/power-log.sh modem [SECONDS]   (default 20: as booted, then cmt_en, gpio 23, held low)
#        scripts/power-log.sh fetch             (after the last phase and a replug)
#        scripts/power-log.sh summary DIR
# One boot, alternating phases, so battery and temperature are the same for both sides:
#   ret  all idle states allowed (CORE retention)       3 times
#   noret  C4 and deeper disabled through sysfs (CORE stays on, PER may retain)  3 times
#   c1   only C1, for scale                                      once, half as long
#   sums ret plus a checksum of a 4 MB RAM file every 2 s        once, twice as long
# The gauge is read every 2 s into RAM. The summary drops the first 10 s of each phase.
# Stops if the panel's supply (vmmc2) is still on after the blank, and notes it again after each
# phase: fb0/blank reads 1 even when the panel is lit (see scripts/panel-check.sh).
# Run-time changes only. Never writes pm_debug/enable_off_mode, never changes the cpuidle governor.
# shellcheck disable=SC2016  # single-quoted text is meant to expand on the phone
set -eu
cd "$(dirname "$0")/.."
on_phone() {
    ssh -o UserKnownHostsFile=build/reference/known_hosts -o HostKeyAlias=n9-rescue \
        -o ConnectTimeout=5 root@192.168.2.15 "$@"
}
summary() {
    awk '
    $1 == "PHASE" { n = $2; t0 = $3; order[++k] = n; next }
    $1 == "S" && $2 - t0 >= 10 { c = -$3 / 1000; v = $4 / 1e6; N[n]++; I[n] += c; Q[n] += c * c; V[n] += v; P[n] += c * v }
    $1 == "RET" { R[n] = $2; next }
    END {
        printf "%-9s %5s %8s %6s %7s %7s %7s\n", "phase", "n", "mean mA", "sd", "V", "mW", "CORE ret"
        for (i = 1; i <= k; i++) { n = order[i]; if (!N[n]) continue
            m = I[n] / N[n]; d = Q[n] / N[n] - m * m; if (d < 0) d = 0
            printf "%-9s %5d %8.1f %6.1f %7.3f %7.0f %7.0f%%\n", n, N[n], m, sqrt(d), V[n] / N[n], P[n] / N[n], R[n] }
    }' "$1/log.txt"
    grep -e '^checksums' -e 'WRONG' -e '^DONE' -e '^cable' -e '^ERR' -e '^PANEL' -e '^CMT_EN' -e '^SUPPLIES' "$1/log.txt" || true
}
case ${1:-} in
start) M=start; S=${2:-120}; T=$((S * 17 / 2 + 60)) ;;
panel) M=panel; S=${2:-25}; T=$((S * 3 + 20)) ;;
ret) M=ret; S=${2:-20}; T=$((S * 4 + 20)) ;;
modem) M=modem; S=${2:-20}; T=$((S * 3 + 20)) ;;
fetch)
    OUT=build/hw/power-$(date +%Y%m%d-%H%M%S); mkdir -p "$OUT"
    on_phone 'cat /tmp/power.log; echo "== dmesg"; dmesg' >"$OUT/log.txt"
    summary "$OUT" | tee "$OUT/summary.txt"
    grep -i -e 'Oops' -e 'eocz' -e 'mismatch' -e 'WARNING' -e 'omap_wdt' "$OUT/log.txt" || true
    echo "in $OUT"; exit ;;
summary) summary "$2"; exit ;;
*) sed -n '2,17p' "$0"; exit 2 ;;
esac
case $S in ''|*[!0-9]*) echo "SECONDS must be a number" >&2; exit 2 ;; esac
{ echo "SECS=$S MODE=$M"; cat <<'PHONE'; } | on_phone 'cat >/tmp/power.sh; rm -f /tmp/power.log; setsid sh /tmp/power.sh </dev/null >/tmp/power.log 2>&1 &'
C=/sys/devices/system/cpu/cpu0/cpuidle; D=/sys/kernel/debug/pm_debug
B=$(echo /sys/class/power_supply/bq27*)
now() { cut -d' ' -f1 /proc/uptime; }
plugged() { [ "$(cat /sys/class/udc/*/state)" = configured ]; }
for r in /sys/class/regulator/*; do [ "$(cat "$r/name")" = vmmc2 ] && PANEL=$r; done
panel_off() { [ "$(cat "$PANEL/num_users")" = 0 ]; }
core_ret() { sed -n 's/^core_pwrdm.*,RET:\([0-9]*\),.*/\1/p' $D/time; }
allow() {    # deepest state name that stays allowed, e.g. C3
    for s in $C/state*; do read -r n <$s/name; v=0; [ "${n#C}" -gt "$1" ] && v=1; echo $v >$s/disable; done
}
phase() {    # name, deepest state, seconds, command run every 2 s
    allow "$2"; echo "PHASE $1 $(now)"
    r0=$(core_ret); read -r t0 _ </proc/uptime; t0=${t0%.*}; t=$t0
    while [ $((t - t0)) -lt "$3" ]; do
        sleep 2; $4
        read -r i <$B/current_now; read -r u <$B/voltage_now
        read -r t _ </proc/uptime; echo "S $t $i $u"; t=${t%.*}
        plugged && { echo "cable back in phase $1, stop"; allow 7; exit; }
    done
    r1=$(core_ret); echo "RET $(busybox awk "BEGIN { printf \"%.1f\", ($r1 - $r0) / 1e7 / ($t - $t0) }")"
    echo "PANEL $1 vmmc2 users $(cat "$PANEL/num_users")"
    echo "SUPPLIES $1$(for r in /sys/class/regulator/*; do u=$(cat "$r/num_users" 2>/dev/null); [ "${u:-0}" -gt 0 ] && echo " $(cat "$r/name")=$u"; done | tr -d '\n')"
    [ "$1" = lit ] || panel_off || echo "ERR panel supply on after phase $1"
    grep . $C/state*/usage | sed 's/.*\(state[0-9]*\).usage:/\1 /' | tr '\n' ' '; echo
}
hash() { N=$((N + 1)); [ "$(sha256sum <$F)" = "$REF" ] || { BAD=$((BAD + 1)); echo "WRONG checksum, run $N at $(now)"; }; }
uname -rv
[ -r "$B/current_now" ] || echo "ERR no gauge"
grep . $C/state*/name $B/temp $B/voltage_now $B/current_now
# DRM's first connector poll, ~14.5 s after boot, lights the panel again without changing fb0/blank.
while read -r t _ </proc/uptime; [ "${t%.*}" -lt 20 ]; do sleep 1; done
echo 1 >/sys/class/graphics/fb0/blank
for l in /sys/class/leds/*; do echo none >$l/trigger; echo 0 >$l/brightness; done 2>/dev/null
for p in /sys/bus/platform/devices/480[67]*.i2c/power/autosuspend_delay_ms; do echo 0 >"$p"; done
sleep 5; panel_off || { echo "ERR panel supply still on after the blank, stop"; exit; }
echo "panel supply off"
F=/tmp/sum.bin; head -c 4000000 /dev/urandom >$F; REF=$(sha256sum <$F); N=0; BAD=0
while plugged; do sleep 1; done
echo "cable out at $(now)"; sleep 8
plugged && { echo "cable back too early"; exit; }
if [ $MODE = panel ]; then
    phase dark1 7 $SECS :
    echo 0 >/sys/class/graphics/fb0/blank; phase lit 7 $SECS :
    echo 1 >/sys/class/graphics/fb0/blank; phase dark2 7 $SECS :
    echo "DONE at $(now): plug the cable in"; exit
fi
if [ $MODE = ret ]; then
    for k in 1 2; do phase ret$k 7 $SECS :; phase noret$k 3 $SECS :; done
    allow 7; echo "DONE at $(now): plug the cable in"; exit
fi
if [ $MODE = modem ]; then
    phase asis 7 $SECS :
    G=/sys/class/gpio; for c in $G/gpiochip*; do [ "$(cat $c/label)" = 48310000.gpio ] && n=$(($(cat $c/base) + 23)); done
    echo "$n" >$G/export; echo low >$G/gpio$n/direction
    echo "CMT_EN gpio $n $(cat $G/gpio$n/direction) value $(cat $G/gpio$n/value)"
    phase off1 7 $SECS :; phase off2 7 $SECS :    # left low: never driven high here
    echo "DONE at $(now): plug the cable in"; exit
fi
for k in 1 2 3; do phase ret$k 7 $SECS :; phase noret$k 3 $SECS :; done
phase c1 1 $((SECS / 2)) :
phase sums 7 $((SECS * 2)) hash
allow 7; echo "checksums $N, wrong $BAD"; grep . $B/temp $B/voltage_now
echo "DONE at $(now): plug the cable in"
PHONE
sleep 2
on_phone 'i=0; until grep -q "^panel supply off" /tmp/power.log; do i=$((i + 1)); [ $i -gt 35 ] && exit 1; sleep 1; done' || { on_phone 'cat /tmp/power.log'; echo "not armed" >&2; exit 1; }
echo "armed. Unplug the cable; plug it back in after about $T s, then: scripts/power-log.sh fetch"
