#!/bin/sh
# What does CORE retention save? Average battery current with the cable out (v35+, RESCUE image).
# Usage: scripts/power-log.sh start [SECONDS]   (default 120 per phase; then unplug the cable)
#        scripts/power-log.sh panel [SECONDS]   (default 25: panel dark, lit, dark, all states allowed)
#        scripts/power-log.sh ret [SECONDS]     (default 20: ret and noret only, twice each)
#        scripts/power-log.sh modem [SECONDS]   (default 20: modem off, on, off; before v46 as booted, then cmt_en held low)
#        scripts/power-log.sh chips [SECONDS]   (default 20: as booted, then one more chip held off per phase)
#        scripts/power-log.sh rest [SECONDS]    (default 20: unused power domains, eMMC, then the lights)
#        scripts/power-log.sh supply [SECONDS]  (default 20: VAUX1 and VMMC2 on as stock has them, touch and camera in reset)
#        scripts/power-log.sh amp [SECONDS]     (default 20: speaker amp's enable, TWL GPIO 7, low; then the panel's reset too)
#        scripts/power-log.sh volt [SECONDS]    (default 20: retention voltage 0.975, 1.2, 0.975 and stock's 0.8375 V)
#        scripts/power-log.sh cke [SECONDS]     (default 20: the SDRAM's CKE pads without their pull-ups, as Nokia's kernel)
#        scripts/power-log.sh dpll [SECONDS]    (default 20: RISKY, owner's OK each time; DPLL3 may stop for 2 phases)
#        scripts/power-log.sh dpll3 [SECONDS]   (default 20, v47+: DPLL3 locked, stopping, locked, stopping by dpll3-idle.c)
#        scripts/power-log.sh soak [SECONDS]    (default 300, v47+: DPLL3 stopping, a checksum every 2 s)
#        scripts/power-log.sh mpuoff [SECONDS]  (default 20, v53+: MPU held at retention, OFF, retention, OFF, OFF with checksums)
#        scripts/power-log.sh off [SECONDS] [BUDGET] [trace]  (default 20 1, v54+: DPLL3 stop, CORE and PER OFF, twice each)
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
# supply: stock idles with VAUX1 and VMMC2 on, we turn them off while the same chips keep VIO. The TWL's group
# registers are written behind the kernel's back (VAUX1 2.8 V, VMMC2 3.0 V, the voltages the kernel set) and put back
# at the end. Then a dump with the cable out: the TWL, pads, GPIO banks, clock and power domains.
# volt: does the voltage really drop in retention? The RET field of PRM_VC_CMD_VAL_0/1 (VDD1, VDD2) set to the "on"
# voltage: if the current does not rise, the drop never happens. Then stock's 0.8375 V, with VOLTSETUP1 longer
# (the kernel's is for 0.975 V: too short a wait would wake CORE under voltage), checksums before and after.
# dpll: DPLL3 locked, automatic, automatic with checksums and the lights, locked. Automatic without advisory 1.85's
# workaround 2 can corrupt RAM or crash: rescue image only, the eMMC is unbound first.
# dpll3, soak: the same with the kernel's workaround 2 (enable, stops and refused of the dpll3_idle module). Checksums
# after every phase; the switch goes off again at the end. The eMMC is unbound first here too.
# mpuoff: pm_debug/enable_off_mode 0 and 1, DPLL3 locked. From v54 on DSS, USBHOST, CAM, SGX and IVA2 go OFF too. A checksum after every phase, and every 2 s in the last one.
# The OFF lines count the OFF entries since boot. The switch goes back to 0 at the end; the eMMC is unbound here too.
# off: BUDGET is how many CORE OFF entries the kernel may make in each off phase (4000000000 for no limit). DPLL3 may
# stop in all phases, so only OFF differs. A checksum after every phase; new kernel messages are marked KMSG.
# With "trace", each phase also records how long the parts of an idle take (kprobes) and which interrupts came; fetch
# saves that as trace-*.txt. The probes cost some time themselves, so do not compare the currents with a run without.
# The gauge is read every 2 s into RAM. The summary drops the first 10 s of each phase.
# Stops if the panel's supply (vmmc2) is still on after the blank, and notes it again after each
# phase: fb0/blank reads 1 even when the panel is lit (see scripts/panel-check.sh).
# Run-time changes only. Only mpuoff and off write pm_debug/enable_off_mode: never do that on a kernel before v53,
# where parts of OFF mode are missing (v52 refuses it). Never changes the cpuidle governor.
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
    grep -e '^checksums' -e 'WRONG' -e '^DONE' -e '^cable' -e '^ERR' -e '^PANEL' -e '^CMT_EN' -e '^LINE' -e '^SET' -e '^SKIP' -e '^GFX' -e '^EMMC' -e '^DPLL' -e '^SUPPLIES' -e '^TWL' -e '^VOLT' -e '^CKE' -e '^STOPS' -e '^OFF' -e '^DOMAINS' -e '^KMSG' "$1/log.txt" || true
}
case ${1:-} in
start) M=start; S=${2:-120}; T=$((S * 17 / 2 + 60)) ;;
panel) M=panel; S=${2:-25}; T=$((S * 3 + 20)) ;;
ret) M=ret; S=${2:-20}; T=$((S * 4 + 20)) ;;
modem) M=modem; S=${2:-20}; T=$((S * 3 + 20)) ;;
chips) M=chips; S=${2:-20}; T=$((S * 7 + 30)) ;;
rest) M=rest; S=${2:-20}; T=$((S * 5 + 20)) ;;
supply) M=supply; S=${2:-20}; T=$((S * 7 + 60)) ;;
amp) M=amp; S=${2:-20}; T=$((S * 4 + 25)) ;;
volt) M=volt; S=${2:-20}; T=$((S * 4 + 25)) ;;
cke) M=cke; S=${2:-20}; T=$((S * 3 + 20)) ;;
dpll) M=dpll; S=${2:-20}; T=$((S * 4 + 25)) ;;
dpll3) M=dpll3; S=${2:-20}; T=$((S * 4 + 25)) ;;
soak) M=soak; S=${2:-300}; T=$((S + 25)) ;;
mpuoff) M=mpuoff; S=${2:-20}; T=$((S * 5 + 25)) ;;
off) M=off; S=${2:-20}; T=$((S * 4 + 30)); BUDGET=${3:-1}; TRACE=${4:-} ;;
fetch)
    OUT=build/hw/power-$(date +%Y%m%d-%H%M%S); mkdir -p "$OUT"
    on_phone 'cat /tmp/power.log; echo "== dmesg"; dmesg' >"$OUT/log.txt"
    for f in $(on_phone 'cd /tmp; ls trace-*.txt 2>/dev/null'); do on_phone "cat /tmp/$f" >"$OUT/$f"; done
    summary "$OUT" | tee "$OUT/summary.txt"
    grep -i -e 'Oops' -e 'eocz' -e 'mismatch' -e 'WARNING' -e 'omap_wdt' "$OUT/log.txt" || true
    echo "in $OUT"; exit ;;
summary) summary "$2"; exit ;;
*) sed -n '2,48p' "$0"; exit 2 ;;
esac
case $S in ''|*[!0-9]*) echo "SECONDS must be a number" >&2; exit 2 ;; esac
case ${BUDGET:=0} in *[!0-9]*) echo "BUDGET must be a number" >&2; exit 2 ;; esac
case ${TRACE:=} in ''|trace) ;; *) echo "only \"trace\" may follow BUDGET" >&2; exit 2 ;; esac
{ echo "SECS=$S MODE=$M BUDGET=$BUDGET TRACE=$TRACE"; cat <<'PHONE'; } | on_phone 'for c in /proc/[0-9]*/cmdline; do [ "$(tr "\0" " " <$c)" = "sh /tmp/power.sh " ] && r=1; done 2>/dev/null    # no pgrep there
    [ -n "${r:-}" ] && { echo "ERR an earlier run is still waiting or measuring: reboot, or kill it on the phone" >&2; exit 1; }
    cat >/tmp/power.sh; rm -f /tmp/power.log /tmp/trace-*.txt; setsid sh /tmp/power.sh </dev/null >/tmp/power.log 2>&1 &'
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
# off, mpuoff: when a run stops early (cable back, signal), the RAM is still checked and the counts printed
early() { [ -n "${LEFT:-}" ] || return 0; LEFT=; hash; offs end; echo "checksums $N, wrong $BAD"; echo "STOPPED early at $(now)"; }
hash() { N=$((N + 1)); [ "$(sha256sum <$F)" = "$REF" ] || { BAD=$((BAD + 1)); echo "WRONG checksum, run $N at $(now)"; }; }
# Chip lines: name, gpio bank address, offset, pad register (48002xxx)
LINES='bt:48310000:26:25f2 bt:49050000:5:2080 gps:49052000:30:210c gps:49052000:27:2106
nfc:49052000:13:20ea nfc:49052000:14:20ec dac:49050000:28:20c6
misc:49058000:18:21d6 misc:49050000:9:2088 misc:49058000:22:21de misc:49050000:8:2086
touch:49052000:17:20f2 cam:49054000:1:2112'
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
if [ $MODE = off ]; then    # before "panel supply off" too
    K=/sys/module/dpll3_idle/parameters
    [ -e $D/core_off_budget ] && [ -e $K/enable ] || { echo "ERR no core_off_budget, needs v54"; exit; }
    grep -q mmcblk /proc/mounts && { echo "ERR eMMC mounted, stop"; exit; }
    trap 'echo 0 >$D/core_off_budget; echo 0 >$D/enable_off_mode; echo 0 >$K/enable; early' EXIT    # also when the cable comes back early
    trap 'exit 1' HUP INT TERM
    echo 0 >$D/core_off_budget
    { echo 1 >$D/enable_off_mode; } 2>/dev/null && [ "$(cat $D/enable_off_mode)" = 1 ] || { echo "ERR kernel refuses OFF mode"; exit; }
    echo 0 >$D/enable_off_mode
fi
if [ $MODE = mpuoff ]; then    # before "panel supply off", so that a refusal comes with the cable still in
    # only v52 and later have this counter; older kernels would take the 1 and go OFF without the groundwork
    [ -e $D/secure_ram_save_fails ] || { echo "ERR kernel before v53, stop"; exit; }
    grep -q mmcblk /proc/mounts && { echo "ERR eMMC mounted, stop"; exit; }
    trap 'echo 0 >$D/enable_off_mode; early' EXIT    # also when the cable comes back early
    trap 'exit 1' HUP INT TERM
    { echo 1 >$D/enable_off_mode; } 2>/dev/null && [ "$(cat $D/enable_off_mode)" = 1 ] || { echo "ERR kernel refuses OFF mode, needs v53"; exit; }
    echo 0 >$D/enable_off_mode
fi
grep . $C/state*/name $B/temp $B/voltage_now $B/current_now
# DRM's first connector poll, ~14.5 s after boot, lights the panel again without changing fb0/blank.
while read -r t _ </proc/uptime; [ "${t%.*}" -lt 20 ]; do sleep 1; done
echo 1 >/sys/class/graphics/fb0/blank
for l in /sys/class/leds/*; do echo none >$l/trigger; echo 0 >$l/brightness; done 2>/dev/null
for p in /sys/bus/platform/devices/480[67]*.i2c/power/autosuspend_delay_ms; do echo 0 >"$p"; done
sleep 5; panel_off || { echo "ERR panel supply still on after the blank, stop"; exit; }
echo "panel supply off"
twl() {    # name, group register, value (0x20 on for the processor, 0x00 off)
    i2cset -f -y 0 0x4b $2 $3 b || echo "ERR i2cset $1"; usleep 50000
    echo "TWL $1 group $(i2cget -f -y 0 0x4b $2) state $(i2cget -f -y 0 0x4b $(($2 + 2))) voltage $(i2cget -f -y 0 0x4b $(($2 + 3)))"
}
dump() {
    for a in 48 49 4a 4b; do echo "== TWL 0x$a"; cat /sys/kernel/debug/regmap/[01]-00$a/registers; done
    echo "== pads"; a=$((0x48002030)); while [ $a -le $((0x48002a58)) ]; do
        [ $a -eq $((0x48002268)) ] && a=$((0x480025a0)); [ $a -eq $((0x480025fc)) ] && a=$((0x48002a00))
        printf '%x %s\n' $a "$(busybox devmem $a 32)"; a=$((a + 4)); done
    echo "== gpio banks: OE, DATAIN, DATAOUT"
    for b in 48310000 49050000 49052000 49054000 49056000 49058000; do
        echo on >/sys/bus/platform/devices/$b.gpio/power/control    # a bank nobody uses has its clock off: bus error
        echo "$b $(m $(printf %x $((0x$b + 0x34)))) $(m $(printf %x $((0x$b + 0x38)))) $(m $(printf %x $((0x$b + 0x3c))))"
        echo auto >/sys/bus/platform/devices/$b.gpio/power/control; done
    echo "== clocks and power"
    for a in 48004000 48004004 48004020 48004024 48004034 48004040 48004904 48004920 48004924 48004934 48004940 48004a00 48004a08 \
        48004a10 48004a18 48004a20 48004a28 48004a30 48004a38 48004a48 48004a4c 48004b00 48004b10 48004b48 48004b4c 48004c00 48004c10 \
        48004c20 48004d00 48004d04 48004d20 48004d24 48004d30 48004d34 48004d40 48004d44 48004d48 48004d50 48004d70 48004e00 48004e10 \
        48004e20 48004e48 48004e4c 48004f00 48004f10 48004f48 48004f4c 48005000 48005010 48005020 48005048 4800504c 48005140 48005148 \
        48005400 48005410 48005448 4800544c 483060e0 483060e4 483060e8 483069e0 483069e4 483069e8 48306ae0 48306ae4 48306ae8 48306be0 \
        48306be4 48306ee0 48306ee4 48306ee8 48306fe0 48306fe4 48306fe8 483070e0 483070e4 483070e8 483071e4 48307220 48307224 48307228 \
        4830722c 48307230 48307234 48307238 48307260 48307264 48307270 48307290 48307294 48307298 4830729c 483072b0 483072c4 483072e0 \
        483073e0 483073e4 483074e0 483074e4 48306050 48002274 480022d8 48002520 6d000010 6d000060 6d000070 6d000080 6d0000b0; do echo "$a $(m $a)"; done
    echo "== dump done"
}
if [ $MODE = supply ]; then
    for l in $LINES; do
        IFS=: read -r c b o p <<X
$l
X
        case $c in touch|cam) line $b $o && echo "LINE $c $b.$o gpio $n: $(state), pad $(busybox devmem 0x4800$p 16)" ;; esac
    done
    # the kernel drops unused supplies ~34 s after boot: wait, so that it does not happen in a phase
    while read -r t _ </proc/uptime; [ "${t%.*}" -lt 40 ]; do sleep 1; done
fi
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
L=/sys/bus/hsi/devices/n9-modem    # v46+: the modem driver holds the lines, off from boot
if [ $MODE = modem ] && [ -e $L/cmt_en/value ]; then
    modem() { echo "$1" >$L/cmt_en/value; echo "$1" >$L/cmt_rst_rq/value; echo "CMT_EN $(cat $L/cmt_en/value) link $(cat /sys/class/net/phonet0/operstate)"; }
    trap 'modem 0' EXIT    # also when the cable comes back early
    ip link set phonet0 up
    phase off1 7 $SECS :
    modem 1; phase on 7 $SECS :
    modem 0; phase off2 7 $SECS :
    echo "DONE at $(now): plug the cable in"; exit
fi
if [ $MODE = modem ]; then
    phase asis 7 $SECS :
    G=/sys/class/gpio; for c in $G/gpiochip*; do [ "$(cat $c/label)" = 48310000.gpio ] && n=$(($(cat $c/base) + 23)); done
    echo "$n" >$G/export; echo low >$G/gpio$n/direction
    echo "CMT_EN gpio $n $(cat $G/gpio$n/direction) value $(cat $G/gpio$n/value)"
    phase off1 7 $SECS :; phase off2 7 $SECS :    # left low: never driven high here
    echo "DONE at $(now): plug the cable in"; exit
fi
if [ $MODE = supply ]; then
    phase asis1 7 $SECS :
    twl VAUX1 0x72 0x20; echo "TWL touch chip answers: $(i2cget -f -y 1 0x4b 0x00 2>&1)"; phase vaux1 7 $SECS :
    twl VMMC2 0x86 0x20; phase both 7 $SECS :
    chip_off touch; chip_off cam; phase bothrst 7 $SECS :
    twl VMMC2 0x86 0x00; twl VAUX1 0x72 0x00; phase offrst 7 $SECS :
    for c in touch cam; do for l in $LINES; do case $l in $c:*) IFS=: read -r c b o p <<X
$l
X
        line $b $o && echo in >$G/gpio$n/direction && echo "SET $c gpio $n back to $(state)" ;; esac; done; done
    phase asis2 7 $SECS :
    dump; echo "DONE at $(now): plug the cable in"; exit
fi
if [ $MODE = amp ]; then
    phase asis1 7 $SECS :
    for gc in $G/gpiochip*; do [ "$(cat $gc/label)" = twl4030 ] && n=$(($(cat $gc/base) + 7)); done
    echo $n >$G/export; echo "LINE amp TWL gpio 7 ($n): $(state)"
    echo low >$G/gpio$n/direction; echo "SET amp now $(state)"; phase ampoff 7 $SECS :
    m 49052090 0x00800000; echo "SET panel reset low: bank 3 out $(m 4905203c)"; phase ampoffrst 7 $SECS :
    m 49052094 0x00800000; echo "SET panel reset back: bank 3 out $(m 4905203c)"
    echo in >$G/gpio$n/direction; echo "SET amp back to $(state)"; phase asis2 7 $SECS :
    echo "DONE at $(now): plug the cable in"; exit
fi
if [ $MODE = volt ]; then
    grep -q mmcblk /proc/mounts && { echo "ERR eMMC mounted, stop"; exit; }
    V0=4830722c; V1=48307230; VS=48307290; vs=$(m $VS)
    [ $(($(m $V0) & 0xff00)) = $((0x1e00)) ] && [ $(($(m $V1) & 0xff00)) = $((0x1e00)) ] || { echo "ERR RET voltage not 0x1E: $(m $V0) $(m $V1)"; exit; }
    ret() { for a in $V0 $V1; do m $a $((($(m $a) & 0xffff00ff) | ($1 << 8))); done; echo "VOLT RET $1: $(m $V0) $(m $V1), VOLTSETUP1 $(m $VS), VOLTCTRL $(m 48307260), VC errors $(m 48306818)"; }
    hash; ret 0x1e; phase v975a 7 $SECS :
    ret 0x30; phase v1200 7 $SECS :
    ret 0x1e; phase v975b 7 $SECS :
    m $VS 0x01100110; ret 0x13; phase v8375 7 $SECS :; hash
    ret 0x1e; m $VS $vs; echo "VOLT VOLTSETUP1 back to $(m $VS)"; hash
    echo "checksums $N, wrong $BAD"; echo "DONE at $(now): plug the cable in"; exit
fi
if [ $MODE = cke ]; then
    cke() { for a in 48002262 48002264; do busybox devmem 0x$a 16 $1; done; echo "CKE pads $(busybox devmem 0x48002262 16) $(busybox devmem 0x48002264 16)"; }
    c0=$(busybox devmem 0x48002262 16); c1=$(busybox devmem 0x48002264 16)
    [ $((c0)) = $((0x118)) ] && [ $((c1)) = $((0x118)) ] || { echo "ERR CKE pads $c0 $c1, expected 0x0118"; exit; }
    hash; echo "CKE pads $c0 $c1"; phase pull1 7 $SECS :
    cke 0x0100; phase nopull 7 $SECS :; hash
    cke 0x0118; phase pull2 7 $SECS :; hash
    echo "checksums $N, wrong $BAD"; echo "DONE at $(now): plug the cable in"; exit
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
if [ $MODE = dpll3 ] || [ $MODE = soak ]; then
    K=/sys/module/dpll3_idle/parameters
    [ -e $K/enable ] || { echo "ERR no dpll3_idle, needs v47"; exit; }
    grep -q mmcblk /proc/mounts && { echo "ERR eMMC mounted, stop"; exit; }
    [ -e /sys/bus/platform/drivers/omap_hsmmc/480b4000.mmc ] && echo 480b4000.mmc >/sys/bus/platform/drivers/omap_hsmmc/unbind
    trap 'echo 0 >$K/enable' EXIT    # also when the cable comes back early
    stops() { echo "STOPS $1: enable $(cat $K/enable) stops $(cat $K/stops) refused $(cat $K/refused) M2 $(m 48004d40) auto $(m 48004d30) refresh $(m 6d0000a4) $(m 6d0000d4)"; }
    hash; stops start
    if [ $MODE = soak ]; then
        echo 1 >$K/enable; phase soak 7 $SECS hash; stops soak
    else
        for k in 1 2; do
            echo 0 >$K/enable; phase locked$k 7 $SECS :; hash; stops locked$k
            echo 1 >$K/enable; phase stop$k 7 $SECS :; hash; stops stop$k
        done
    fi
    echo 0 >$K/enable; hash; stops end
    echo "checksums $N, wrong $BAD"; echo "DONE at $(now): plug the cable in"; exit
fi
if [ $MODE = mpuoff ]; then
    [ -e /sys/bus/platform/drivers/omap_hsmmc/480b4000.mmc ] && echo 480b4000.mmc >/sys/bus/platform/drivers/omap_hsmmc/unbind
    count() { sed -n "s/^$1_pwrdm.*,OFF:\([0-9]*\),.*/\1/p" $D/count; }
    offs() { echo "OFF $1: switch $(cat $D/enable_off_mode) MPU $(count mpu) CORE $(count core) PER $(count per) secure RAM saves $(cat $D/secure_ram_saves) failed $(cat $D/secure_ram_save_fails)"; }
    hash; offs start; LEFT=1
    for k in 1 2; do
        echo 0 >$D/enable_off_mode; phase ret$k 7 $SECS :; hash; offs ret$k
        echo 1 >$D/enable_off_mode; phase mpuoff$k 7 $SECS :; hash; offs mpuoff$k
    done
    phase mpusums 7 $SECS hash; offs mpusums
    echo 0 >$D/enable_off_mode; LEFT=; hash; offs end
    echo "checksums $N, wrong $BAD"; echo "DONE at $(now): plug the cable in"; exit
fi
if [ $MODE = off ]; then
    [ -e /sys/bus/platform/drivers/omap_hsmmc/480b4000.mmc ] && echo 480b4000.mmc >/sys/bus/platform/drivers/omap_hsmmc/unbind
    count() { sed -n "s/^$1_pwrdm.*,OFF:\([0-9]*\),RET:\([0-9]*\),.*/\1 ret \2/p" $D/count; }
    TR=/sys/kernel/tracing
    if [ -n "$TRACE" ]; then
        [ -e $TR/kprobe_events ] || mount -t tracefs tracefs $TR
        echo 0 >$TR/tracing_on; echo 0 >$TR/events/enable; echo >$TR/kprobe_events
        for f in omap3_enter_idle_bm omap3_save_secure_ram _enable_sysc omap_i2c_runtime_resume; do
            echo "p:$f $f" >>$TR/kprobe_events; echo "r:${f}_ret $f" >>$TR/kprobe_events; done
        # Wake-up status (WKUP, CORE 1 and 3, PER, PRCM interrupt), pending interrupts, and the clockevent timer (GPT1:
        # it interrupts when the counter passes ffffffff, 32768 steps a second). Virtual addresses: physical + b2000000.
        W=
        for a in wkup=306cb0 core1=306ab0 core3=306ab8 per=3070b0 prcm=306818 irq0=200098 irq1=2000b8 irq2=2000d8 gpt=318028 gptst=318018; do
            W="$W ${a%=*}=@0xfa${a#*=}:x32"; done
        for f in omap3_dpll3_idle_enter omap3_dpll3_idle_exit; do echo "p:$f $f$W" >>$TR/kprobe_events; done
        echo 4096 >$TR/buffer_size_kb; echo 1 >$TR/events/kprobes/enable
        echo 1 >$TR/events/irq/irq_handler_entry/enable
        [ "$(grep -c . $TR/kprobe_events)" = 10 ] || echo "ERR not all probes set"
    fi
    trace() {    # start or stop, phase
        [ -n "$TRACE" ] || return 0
        case $1 in
        start) echo >$TR/trace; { echo "== interrupts before"; cat /proc/interrupts; grep . $C/state*/time; } >/tmp/trace-$2.txt; echo 1 >$TR/tracing_on ;;
        stop) echo 0 >$TR/tracing_on; { echo "== interrupts after"; cat /proc/interrupts; grep . $C/state*/time; echo "== trace"; cat $TR/trace; } >>/tmp/trace-$2.txt ;;
        esac
    }
    kmsg() { l=$(dmesg | wc -l); dmesg | tail -n $((l - KL)) | sed 's/^/KMSG /'; KL=$l; }
    offs() {
        echo "OFF $1: switch $(cat $D/enable_off_mode) budget left $(cat $D/core_off_budget) MPU $(count mpu) CORE $(count core) PER $(count per) secure RAM saves $(cat $D/secure_ram_saves) failed $(cat $D/secure_ram_save_fails) last $(cat $D/secure_ram_save_ret)"
        echo "DOMAINS $1: $(sed -n 's/^\(cam\|dss\|iva2\|sgx\|usbhost\)_pwrdm (\([A-Z]*\)),OFF:\([0-9]*\),.*/\1 \2 off \3;/p' $D/count | tr '\n' ' ')"
        echo "STOPS $1: enable $(cat $K/enable) stops $(cat $K/stops) refused $(cat $K/refused) M2 $(m 48004d40) auto $(m 48004d30) refresh $(m 6d0000a4) $(m 6d0000d4) SDRC_POWER $(m 6d000070) CKE $(m 48002260) $(m 48002264)"
        kmsg
    }
    KL=$(dmesg | wc -l); hash; offs start; LEFT=1
    echo 1 >$K/enable
    for k in 1 2; do
        echo 0 >$D/enable_off_mode; trace start stop$k; phase stop$k 7 $SECS :; trace stop stop$k; hash; offs stop$k
        echo $BUDGET >$D/core_off_budget; echo 1 >$D/enable_off_mode; trace start off$k; phase off$k 7 $SECS :; trace stop off$k
        n=$(cat $D/core_off_budget); echo 0 >$D/core_off_budget; hash; echo "OFF off$k used $((BUDGET - n)) of $BUDGET"; offs off$k
    done
    echo 0 >$D/enable_off_mode; echo 0 >$K/enable; LEFT=; hash; offs end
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
