#!/bin/sh
# Suspend the N9 (rescue system, v67 or later) to retention or CORE OFF, and check what comes back. The owner must be present.
# Usage: scripts/suspend-test.sh MODE
#   dry              cable in: the kernel's pm_test levels, 5 s each. Drivers suspend, the phone does not sleep.
#   ret N            N sleeps of 10 s in retention, woken by the RTC
#   off N [--parked] N sleeps of 10 s with CORE OFF. --parked: sys_off_mode stays quiet, so no supply is cut
#   wdt ret|off      a sleep without an alarm: the watchdog must RESET the phone after about 30 s. off is parked
#   key | usb        one sleep with CORE OFF without an alarm: press the power key, or plug the cable in
#   long SECONDS     one sleep with CORE OFF WITHOUT THE WATCHDOG (at most 600 s): nothing resets a phone that does not wake
#   fetch            save the log, dmesg and pstore to build/hw/suspend-DATE
# All but dry, wdt ret and usb want the cable out after READY; usb wants it out first and then in again. One flash of the
# LEDs before a sleep. Nothing here writes to the eMMC, and every switch is off again at the end.
# Run a waiter with the same rescue image next to it: scripts/wait-nolo.sh.
usage() { sed -n '3,12s/^# //p' "$0" >&2; exit 2; }
num() { case $1 in ''|*[!0-9]*) usage ;; esac; [ "$1" -ge 1 ] && [ "$1" -le "$2" ] || usage; }

if [ "$1" != phone ]; then
    MODE=${1:-}; N=1; PARK=0; SECS=10
    case $MODE in
    dry|key|usb|fetch) [ $# = 1 ] || usage ;;
    ret) [ $# = 2 ] || usage; num "$2" 50; N=$2 ;;
    off) [ $# = 2 ] || { [ $# = 3 ] && [ "$3" = --parked ]; } || usage; num "$2" 50; N=$2; [ $# = 2 ] || PARK=1 ;;
    wdt) [ $# = 2 ] || usage; case $2 in ret) ;; off) PARK=1 ;; *) usage ;; esac; MODE=wdt$2 ;;
    long) [ $# = 2 ] || usage; num "$2" 600; SECS=$2 ;;
    *) usage ;;
    esac
    cd "$(dirname "$0")/.." || exit 1
    resc() { ssh -o UserKnownHostsFile=build/reference/known_hosts -o HostKeyAlias=n9-rescue -o BatchMode=yes -o ConnectTimeout=4 root@192.168.2.15 "$@"; }
    if [ "$MODE" = fetch ]; then
        L=build/hw/suspend-$(date +%Y%m%d-%H%M%S); mkdir -p "$L"
        resc 'cat /tmp/suspend.log' >"$L/log.txt" 2>/dev/null || echo "no log: the phone has restarted since the test"
        resc dmesg >"$L/dmesg.txt" || exit 1
        resc 'cat /sys/fs/pstore/* 2>/dev/null' >"$L/pstore.txt"
        echo "$L"; cat "$L/log.txt"; echo "last test line in pstore: $(grep -a 'suspend-test: ' "$L/pstore.txt" | tail -n 1)"
        exit 0
    fi
    resc 'cat >/tmp/suspend.sh' <"scripts/${0##*/}" || exit 1
    resc "trap '' HUP; sh /tmp/suspend.sh phone $MODE $N $PARK $SECS >/tmp/suspend.log 2>&1 </dev/null &"
    sleep 5; resc 'cat /tmp/suspend.log'
    exit 0
fi

# From here on the phone
MODE=$2 N=$3 PARK=$4 SECS=$5
D=/sys/kernel/debug/pm_debug; K=/sys/module/dpll3_idle/parameters/enable; W=/sys/module/ti_sysc/parameters/wdt_in_suspend
R=/sys/class/rtc/rtc0; T=/sys/power/pm_test; F=/tmp/suspend.bin; PAD=0x48002a18; B=$(echo /sys/class/power_supply/bq27*)
OFF=1 ALARM=$SECS WDT=1
case $MODE in
dry) OFF=0; WDT=0; ALARM= ;;
ret) OFF=0 ;;
wdtret) OFF=0; ALARM= ;;
wdtoff|key|usb) ALARM= ;;
long) WDT=0 ;;
esac
now() { cut -d' ' -f1 /proc/uptime; }
err() { echo "ERR $*"; exit 1; }
plugged() { [ "$(cat /sys/class/udc/*/state)" = configured ]; }
flash() { for v in 255 0; do for l in /sys/class/leds/*; do echo $v >"$l/brightness"; done; usleep 300000; done 2>/dev/null; }
pad() { echo $(($(busybox devmem $PAD) & 0xffff)); }
count() { awk -F'[:,]' -v d="$1_pwrdm" -v s="$2" 'index($0, d " ") == 1 { for (i = 2; i < NF; i++) if ($i == s) print $(i + 1) }' $D/count; }
switches_off() {
    echo 0 >$D/suspend_off_budget; echo 0 >$D/core_off_budget; echo 0 >$D/enable_off_mode
    [ ! -e $W ] || echo N >$W
    [ ! -e $T ] || echo none >$T
    echo N >$K; echo 0 >$R/wakealarm
} 2>/dev/null

trap switches_off EXIT; trap 'exit 1' INT TERM
! grep -q mmcblk /proc/mounts || err "eMMC mounted"
cap=$(cat "$B/capacity"); [ "${cap:-0}" -gt 50 ] || err "battery at $cap %, needs more than 50"
[ -e $D/suspend_off_budget ] || err "no suspend_off_budget, needs v67"
if [ $WDT = 1 ]; then
    [ -e $W ] || err "no wdt_in_suspend, needs v67"
    echo Y >$W; [ "$(cat $W)" = Y ] || err "the watchdog would stop in suspend"
    ok=0
    for w in /sys/class/watchdog/watchdog*; do
        [ "$(cat "$w/identity")" = "OMAP Watchdog" ] && [ "$(cat "$w/state")" = active ] && [ "$(cat "$w/timeout")" = 30 ] && ok=1
    done
    [ $ok = 1 ] || err "the OMAP watchdog is not running with 30 s"
fi
[ "$PARK" = 0 ] || busybox devmem $PAD 16 0x011f
want=$((0x0100)); [ "$PARK" = 0 ] || want=$((0x011f))
[ "$(pad)" = "$want" ] || err "sys_off_mode pad reads $(busybox devmem $PAD)"
M=/sys/bus/platform/drivers/omap_hsmmc; [ ! -e $M/480b4000.mmc ] || echo 480b4000.mmc >$M/unbind
echo N >/sys/module/printk/parameters/console_suspend
head -c 4000000 /dev/urandom >$F; REF=$(sha256sum <$F)

sleep_once() {    # label; the log shows this line last if the phone does not come back
    echo "suspend-test: $1" >/dev/kmsg
    t0=$(cat $R/since_epoch); u0=$(now)
    echo mem >/sys/power/state; rc=$?
    ma=$(cat "$B/current_now"); t1=$(cat $R/since_epoch)
}
check() {    # label: RAM and kernel messages after a wake-up
    [ "$(sha256sum <$F)" = "$REF" ] || { echo "WRONG checksum after $1, stop"; exit 1; }
    dmesg | tail -n +$((KL + 1)) | sed 's/^/KMSG /'
}

if [ "$MODE" = dry ]; then
    [ -e $T ] || err "no pm_test"
    for l in freezer devices platform processors core; do
        echo $l >$T; grep -q "$l" $T || err "pm_test does not take $l"
        KL=$(dmesg | wc -l); sleep_once "dry $l"; echo "DRY $l rc $rc, $((t1 - t0)) s"; check "$l"
    done
    echo none >$T; echo "DONE $(now)"; exit 0
fi

echo 1 >/sys/class/graphics/fb0/blank
for l in /sys/class/leds/*; do echo none >"$l/trigger"; echo 0 >"$l/brightness"; done 2>/dev/null
echo "READY $MODE, $N sleeps, pad $(busybox devmem $PAD), battery $cap %"
if [ "$MODE" != wdtret ]; then
    i=0; while plugged; do sleep 1; i=$((i + 1)); [ $i -lt 900 ] || err "cable never pulled"; done
    sleep 6; ! plugged || err "cable out only briefly"
fi
echo Y >$K
k=0
while [ $k -lt "$N" ]; do
    k=$((k + 1)); L="$MODE $k/$N"; KL=$(dmesg | wc -l); flash; sleep 2
    c0="$(count mpu OFF) $(count core OFF) $(count per OFF) $(count core RET)"; f0=$(cat $D/secure_ram_save_fails)
    co=$(count core OFF); cr=$(count core RET)
    echo 0 >$R/wakealarm
    if [ -n "$ALARM" ]; then
        echo "+$ALARM" >$R/wakealarm; [ -n "$(cat $R/wakealarm)" ] || err "no RTC alarm, not going to sleep"
    fi
    [ $OFF = 0 ] || { echo 1 >$D/enable_off_mode; echo 1 >$D/suspend_off_budget; }
    sleep_once "$L"
    echo 0 >$D/suspend_off_budget; echo 0 >$D/enable_off_mode
    sleep 2; ma2=$(cat "$B/current_now")
    echo "SLEEP $L rc $rc, $((t1 - t0)) s, wake irq $(cat /sys/power/pm_wakeup_irq 2>/dev/null), mA $((-ma / 1000)) then $((-ma2 / 1000))," \
        "MPU CORE PER OFF, CORE RET: $c0 -> $(count mpu OFF) $(count core OFF) $(count per OFF) $(count core RET)," \
        "up $u0 -> $(now), pad $(busybox devmem $PAD)"
    check "$L"
    [ $rc = 0 ] || { echo "STOP: suspend failed"; exit 1; }
    [ "$(cat $D/secure_ram_save_fails)" = "$f0" ] || { echo "STOP: secure RAM not saved"; exit 1; }
    [ "$(pad)" = "$want" ] || { echo "STOP: sys_off_mode pad changed"; exit 1; }
    if [ $OFF = 1 ]; then [ "$(count core OFF)" -gt "$co" ] || { echo "STOP: CORE was not OFF"; exit 1; }
    else [ "$(count core RET)" -gt "$cr" ] || { echo "STOP: CORE was not in retention"; exit 1; }; fi
    [ $k = "$N" ] || ! plugged || { echo "STOP: cable back early"; exit 1; }
done
flash; flash; flash; echo "DONE $(now)"
