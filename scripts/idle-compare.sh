#!/bin/sh
# The same idle measurement and register dump on our rescue image and on the 6.18 reference (rescue SSH in both), to
# see what the reference does differently in CORE retention. OFF mode is off at boot in both and stays off.
# Usage: scripts/idle-compare.sh start [SECONDS]   (default 30 per phase; then unplug the cable for the time it says)
#        scripts/idle-compare.sh fetch             (after the replug; build/hw/idle-<kernel>-<time>/)
#        scripts/idle-compare.sh diff DIR1 DIR2    (registers that differ)
# Phases: asis, then the modem's enable (cmt_en, GPIO 23) low. Then power-log.sh's dump, with the cable still out.
# The gauge (bq27521) is read over I2C directly: the reference has no driver for it loaded.
# END A REFERENCE SESSION WITH poweroff, NEVER with a reboot into our kernel: the reference loads Nokia's TWL sleep
# scripts (VDD1/VDD2 off in sleep), and our DPLL3 warm reset would run them: dead until the battery is pulled.
# shellcheck disable=SC2016  # single-quoted text is meant to expand on the phone
set -eu
cd "$(dirname "$0")/.."
on_phone() {
    ssh -o UserKnownHostsFile=build/reference/known_hosts -o HostKeyAlias=n9-rescue \
        -o ConnectTimeout=5 root@192.168.2.15 "$@"
}
case ${1:-} in
start) S=${2:-30} ;;
fetch)
    OUT=build/hw/idle-$(on_phone uname -r)-$(date +%Y%m%d-%H%M%S); mkdir -p "$OUT"
    on_phone 'cat /tmp/idle.log; echo "== dmesg"; dmesg' >"$OUT/log.txt"
    awk '$1 == "PHASE" { n = $2; t0 = $3; o[++k] = n } $1 == "S" && $2 - t0 >= 8 { N[n]++; I[n] += $3; if ($3 > M[n]) M[n] = $3 }
        END { for (i = 1; i <= k; i++) if (N[o[i]]) printf "%-8s n %d mean %.1f mA max %d\n", o[i], N[o[i]], I[o[i]] / N[o[i]], M[o[i]] }' "$OUT/log.txt" | tee "$OUT/summary.txt"
    grep -e '^ERR' -e '^cable' -e '^DONE' -e '^CMT' -e '^RES' "$OUT/log.txt"; echo "in $OUT"; exit ;;
diff)
    for d in "$2" "$3"; do awk '/^== TWL/ { p = "twl" $3 ":" } /^== pads/ { p = "pad:" } /^== gpio/ { p = "gpio:" } /^== clocks/ { p = "reg:" }
        /^== dump done/ { exit } p && !/^==/ { k = $1; sub(/:$/, "", k); $1 = ""; print p k $0 }' "$d/log.txt" | sort >"$d/regs.txt"; done
    join -a1 -a2 -e none -o 0,1.2,1.3,1.4,2.2,2.3,2.4 "$2/regs.txt" "$3/regs.txt" | awk '$2 $3 $4 != $5 $6 $7' | sed 's/ none none/ /g'; exit ;;
*) sed -n '2,11p' "$0"; exit 2 ;;
esac
case $S in ''|*[!0-9]*) echo "SECONDS must be a number" >&2; exit 2 ;; esac
{ echo "SECS=$S"; cat <<'PHONE'
now() { cut -d' ' -f1 /proc/uptime; }
plugged() { [ "$(cat /sys/class/udc/*/state)" = configured ]; }
D=/sys/kernel/debug/pm_debug
times() { sed -n 's/^\([a-z0-9_]*_pwrdm\) .*OFF:\([0-9]*\),RET:\([0-9]*\),.*/\1 \2 \3/p' $D/time; }
for b in 0 1 2 3; do i2cget -f -y $b 0x55 0x08 w >/dev/null 2>&1 && GB=$b; done
phase() {
    read -r t0 _ </proc/uptime; echo "PHASE $1 $t0"; times >/tmp/a; t0=${t0%.*}; t=$t0
    while [ $((t - t0)) -lt $SECS ]; do
        sleep 2; i=$(($(i2cget -f -y $GB 0x55 0x0e w))); [ $i -gt 32767 ] && i=$((i - 65536))
        read -r t _ </proc/uptime; echo "S $t $((-i)) $(($(i2cget -f -y $GB 0x55 0x0c w)))"; t=${t%.*}
        plugged && { echo "ERR cable back in phase $1"; exit; }
    done
    times >/tmp/b; awk -v s=$((t - t0)) -v n="$1" 'NR == FNR { o[$1] = $2; r[$1] = $3; next }
        { printf "RES %s %s OFF %.0f%% RET %.0f%%\n", n, $1, ($2 - o[$1]) / 1e7 / s, ($3 - r[$1]) / 1e7 / s }' /tmp/a /tmp/b
}
PHONE
  sed -n '/^m() /p; /^dump() {/,/^}/p' scripts/power-log.sh
  cat <<'PHONE'
uname -rv; echo "gauge on bus ${GB:-none}"; [ -n "$GB" ] || { echo "ERR no gauge"; exit; }
echo "OFF mode $(cat $D/enable_off_mode 2>/dev/null)"
[ "$(cat $D/enable_off_mode 2>/dev/null || echo 0)" = 0 ] || { echo "ERR OFF mode is on"; exit; }
while read -r t _ </proc/uptime; [ "${t%.*}" -lt 40 ]; do sleep 1; done
echo 1 >/sys/class/graphics/fb0/blank
for l in /sys/class/leds/*; do echo none >$l/trigger; echo 0 >$l/brightness; done 2>/dev/null
for p in /sys/bus/platform/devices/480[67]*.i2c/power/autosuspend_delay_ms; do echo 0 >"$p"; done
grep . /sys/devices/system/cpu/cpu0/cpuidle/state*/name
echo ARMED
while plugged; do sleep 1; done
echo "cable out at $(now)"; sleep 8
phase asis
echo "CMT_EN before: OE $(m 48310034) OUT $(m 4831003c)"
m 48310090 0x00800000; m 48310034 $(($(m 48310034) & 0xff7fffff)); echo "CMT_EN after: OE $(m 48310034) OUT $(m 4831003c)"
phase modemoff
cat $D/count; grep . /sys/devices/system/cpu/cpu0/cpuidle/state*/usage
dump; echo "DONE at $(now)"
PHONE
} | on_phone 'cat >/tmp/idle.sh; rm -f /tmp/idle.log; setsid sh /tmp/idle.sh </dev/null >/tmp/idle.log 2>&1 &'
on_phone 'i=0; until grep -q "^ARMED" /tmp/idle.log; do i=$((i + 1)); [ $i -gt 50 ] && exit 1; sleep 1; done' || { on_phone 'cat /tmp/idle.log'; echo "not armed" >&2; exit 1; }
echo "armed. Unplug the cable for $((2 * S + 20)) s, then plug it in and run: scripts/idle-compare.sh fetch"
