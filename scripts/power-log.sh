#!/bin/sh
# What does CORE retention save? Average battery current with the cable out (v35+, RESCUE image).
# Usage: scripts/power-log.sh start [SECONDS]   (default 120 per phase; then unplug the cable)
#        scripts/power-log.sh panel [SECONDS]   (default 25: panel dark, lit, dark, all states allowed)
#        scripts/power-log.sh ret [SECONDS]     (default 20: ret and noret only, twice each)
#        scripts/power-log.sh modem [SECONDS]   (default 20: as booted, then cmt_en, gpio 23, held low)
#        scripts/power-log.sh chips [SECONDS]   (default 20: as booted, then one more chip held off per phase)
#        scripts/power-log.sh rest [SECONDS]    (default 20: unused power domains, eMMC, then the lights)
#        scripts/power-log.sh dpll [SECONDS]    (default 20: RISKY, owner's OK each time; DPLL3 may stop for 2 phases)
#        scripts/power-log.sh fetch             (after the last phase and a replug)
#        scripts/power-log.sh summary DIR
# One boot, alternating phases, so battery and temperature are the same for both sides:
#   ret  all idle states allowed (CORE retention)       3 times
#   noret  C4 and deeper disabled through sysfs (CORE stays on, PER may retain)  3 times
#   c1   only C1, for scale                                      once, half as long
#   sums ret plus a checksum of a 4 MB RAM file every 2 s        once, twice as long
# chips: Bluetooth, GPS, NFC, DAC33, then FM, LED, vibra and TV-out together; all lines are "low = off"
# (external/linux_mainline_rm696, omap3-n9-nokia.dtsi and -audio.dtsi). Lines found already driven low are
# only logged (LINE), and a chip with nothing to change gets no phase. Only ever drives low.
# rest: SGX (off) and CAM (retention) really asleep, left on, asleep again; then the eMMC unbound (its supply off;
# never with it mounted); last, GPIO 92 high: the front and back lights are then lit while sys_clk is requested.
# dpll: DPLL3 locked, automatic, automatic with checksums and the lights, locked. Automatic without advisory 1.85's
# workaround 2 can corrupt RAM or crash: rescue image only, the eMMC is unbound first.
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
    grep -e '^checksums' -e 'WRONG' -e '^DONE' -e '^cable' -e '^ERR' -e '^PANEL' -e '^CMT_EN' -e '^LINE' -e '^SET' -e '^SKIP' -e '^GFX' -e '^EMMC' -e '^DPLL' -e '^SUPPLIES' "$1/log.txt" || true
}
case ${1:-} in
start) M=start; S=${2:-120}; T=$((S * 17 / 2 + 60)) ;;
panel) M=panel; S=${2:-25}; T=$((S * 3 + 20)) ;;
ret) M=ret; S=${2:-20}; T=$((S * 4 + 20)) ;;
modem) M=modem; S=${2:-20}; T=$((S * 3 + 20)) ;;
chips) M=chips; S=${2:-20}; T=$((S * 7 + 30)) ;;
rest) M=rest; S=${2:-20}; T=$((S * 5 + 20)) ;;
dpll) M=dpll; S=${2:-20}; T=$((S * 4 + 25)) ;;
fetch)
    OUT=build/hw/power-$(date +%Y%m%d-%H%M%S); mkdir -p "$OUT"
    on_phone 'cat /tmp/power.log; echo "== dmesg"; dmesg' >"$OUT/log.txt"
    summary "$OUT" | tee "$OUT/summary.txt"
    grep -i -e 'Oops' -e 'eocz' -e 'mismatch' -e 'WARNING' -e 'omap_wdt' "$OUT/log.txt" || true
    echo "in $OUT"; exit ;;
summary) summary "$2"; exit ;;
*) sed -n '2,27p' "$0"; exit 2 ;;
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
# Chip lines: name, gpio bank address, offset, pad register (48002xxx)
LINES='bt:48310000:26:25f2 bt:49050000:5:2080 gps:49052000:30:210c gps:49052000:27:2106
nfc:49052000:13:20ea nfc:49052000:14:20ec dac:49050000:28:20c6
misc:49058000:18:21d6 misc:49050000:9:2088 misc:49058000:22:21de misc:49050000:8:2086'
G=/sys/class/gpio
line() {    # bank offset: sets n, exports the line if needed (its direction and level stay as they are)
    n=; for gc in $G/gpiochip*; do [ "$(cat $gc/label)" = "$1.gpio" ] && n=$(($(cat $gc/base) + $2)); done
    [ -n "$n" ] || { echo "ERR no gpio bank $1"; return 1; }
    [ -e $G/gpio$n ] || echo $n >$G/export
    [ -e $G/gpio$n/direction ] || { echo "ERR gpio $n not exported"; return 1; }
}
state() { echo "$(cat $G/gpio$n/direction) $(cat $G/gpio$n/value)"; }
chip_off() {    # drive the chip's lines low; false if they all were already
    ch=1
    for l in $LINES; do
        IFS=: read -r c b o p <<X
$l
X
        [ "$c" = "$1" ] || continue
        line $b $o || continue
        [ "$(state)" = "out 0" ] && continue
        echo low >$G/gpio$n/direction; echo "SET $c gpio $n now $(state)"; ch=0
    done
    return $ch
}
m() { busybox devmem 0x$1 32 $2; }
gfx() {    # 0/1: SGX off, CAM retention; 3/3: both on but idle. A software wake and sleep makes it happen.
    m 48306be0 $((0x30104 | $1)); m 48306fe0 $((0x30104 | $2))
    for a in 48004b48 48004f48; do m $a 2; done; sleep 1
    for a in 48004b48 48004f48; do m $a 1; done; sleep 1
    for a in 48004b48 48004f48; do m $a 3; done
    echo "GFX SGX $(m 48306be4) CAM $(m 48306fe4)"
}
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
if [ $MODE = chips ]; then
    for l in $LINES; do
        IFS=: read -r c b o p <<X
$l
X
        line $b $o && echo "LINE $c $b.$o gpio $n: $(state), pad $(busybox devmem 0x4800$p 16)"
    done
    echo "== TWL power registers"; cat /sys/kernel/debug/regmap/0-004b/registers
    echo "== lines ready"
fi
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
if [ $MODE = dpll ]; then
    grep -q mmcblk /proc/mounts && { echo "ERR eMMC mounted, stop"; exit; }
    [ -e /sys/bus/platform/drivers/omap_hsmmc/480b4000.mmc ] && echo 480b4000.mmc >/sys/bus/platform/drivers/omap_hsmmc/unbind
    old=$(m 48004d30); [ "$old" = 0x00000008 ] || { echo "ERR CM_AUTOIDLE_PLL $old, expected 8, stop"; exit; }
    L=/sys/class/leds/debug::sleep/brightness
    phase locked1 7 $SECS :
    m 48004d30 0x9; echo "DPLL3 auto: $(m 48004d30)"
    phase auto 7 $SECS :; hash
    echo 1 >$L; phase autosums 7 $SECS hash; echo 0 >$L
    m 48004d30 0x8; echo "DPLL3 locked: $(m 48004d30)"; hash
    phase locked2 7 $SECS :
    echo "checksums $N, wrong $BAD"; echo "DONE at $(now): plug the cable in"; exit
fi
if [ $MODE = rest ]; then
    gfx 0 1; phase gfxoff1 7 $SECS :
    gfx 3 3; phase gfxon 7 $SECS :
    gfx 0 1; phase gfxoff2 7 $SECS :
    if grep -q mmcblk /proc/mounts; then echo "ERR eMMC mounted, not unbound"; else
        echo 480b4000.mmc >/sys/bus/platform/drivers/omap_hsmmc/unbind; echo "EMMC unbound, $(ls /sys/bus/mmc/devices | tr '\n' ' ')left"
        phase emmcoff 7 $SECS :
    fi
    echo 1 >/sys/class/leds/debug::sleep/brightness; phase lights 7 $SECS :
    echo 0 >/sys/class/leds/debug::sleep/brightness
    echo "DONE at $(now): plug the cable in"; exit
fi
if [ $MODE = chips ]; then
    phase asis 7 $SECS :
    for k in bt gps nfc dac misc; do
        if chip_off $k; then phase $k 7 $SECS :; else echo "SKIP $k: already off"; fi
    done
    phase end 7 $SECS :    # lines stay low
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
