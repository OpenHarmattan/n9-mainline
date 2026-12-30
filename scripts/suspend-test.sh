#!/bin/sh
# Suspend the N9 (rescue system, v73 or later, long sleeps v77) to retention or CORE OFF, and check what comes back. The owner must be present.
# Usage: scripts/suspend-test.sh MODE
#   dry               cable in: the kernel's pm_test levels, 5 s each. Drivers suspend, the phone does not sleep.
#   ret N [--cable]   N sleeps of 10 s in retention, woken by the RTC. --cable: with the cable in
#   off N [--parked]  N sleeps of 10 s with CORE OFF. --parked: sys_off_mode stays quiet, so no supply is cut
#   wdt ret [--cable | --late] | wdt off [--connected]
#                     a watchdog must RESET the phone after about 30 s. Cable out: it is then off until the alarm (45 s) starts it.
#                     off is parked, --connected cuts the supplies. --late: the alarm comes after 90 s, to tell it from the watchdog
#   key | usb [SECONDS]
#                     one sleep with CORE OFF: press the power key, or plug the cable in, 5 to 15 s after the flash.
#                     An alarm after 20 s wakes the phone if that does not work. SECONDS (30 to 600): as long, and at any time in it
#   long SECONDS [--cable]
#                     one sleep with CORE OFF with the OMAP watchdog stopped (30 to 600 s): only the alarm, key and cable wake it.
#                     The kernel feeds the TWL5031's watchdog every 25 s (v75; up to v74 the phone RESETS after about 30 s).
#                     --cable: with the cable in, in retention, but CORE stays on
#   feed N [--cable]  N sleeps like long with an alarm after 26 s, each started a bit earlier or later than the last, so
#                     that the alarm comes closer and closer to the feeding. None may be lost
#   fetch             save the log, dmesg and pstore to build/hw/suspend-DATE
# Pull the cable after READY, but for dry and --cable. The LEDs flash once 2 s before each sleep and three times at the
# end. DONE in the log means passed. Nothing here writes to the eMMC; it stays unbound until the next boot.
# Run a waiter with the same rescue image next to it: scripts/wait-nolo.sh.
usage() { sed -n '3,27s/^# //p' "$0" >&2; exit 2; }
num() { case $1 in ''|*[!0-9]*) usage ;; esac; [ "$1" -ge 1 ] && [ "$1" -le "$2" ] || usage; }

if [ "$1" != phone ]; then
    MODE=${1:-}; N=1; PARK=0; SECS=10; CABLE=0
    case $MODE in
    dry|fetch) [ $# = 1 ] || usage ;;
    key|usb) SECS=20; [ $# = 1 ] || { [ $# = 2 ] || usage; num "$2" 600; [ "$2" -ge 30 ] || usage; SECS=$2; } ;;
    feed) [ $# = 2 ] || { [ $# = 3 ] && [ "$3" = --cable ]; } || usage; num "$2" 50; N=$2; SECS=26; [ $# = 2 ] || CABLE=1 ;;
    ret) [ $# = 2 ] || { [ $# = 3 ] && [ "$3" = --cable ]; } || usage; num "$2" 50; N=$2; [ $# = 2 ] || CABLE=1 ;;
    off) [ $# = 2 ] || { [ $# = 3 ] && [ "$3" = --parked ]; } || usage; num "$2" 50; N=$2; [ $# = 2 ] || PARK=1 ;;
    wdt)
        [ $# = 2 ] || [ $# = 3 ] || usage
        case "$2 ${3:-}" in 'ret ') ;; 'ret --cable') CABLE=1 ;; 'ret --late') SECS=90 ;; 'off ') PARK=1 ;; 'off --connected') ;; *) usage ;; esac
        MODE=wdt$2 ;;
    long)
        [ $# = 2 ] || { [ $# = 3 ] && [ "$3" = --cable ]; } || usage
        num "$2" 600; [ "$2" -ge 30 ] || usage; SECS=$2; [ $# = 2 ] || CABLE=1 ;;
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
    resc "trap '' HUP; sh /tmp/suspend.sh phone $MODE $N $PARK $SECS $CABLE >/tmp/suspend.log 2>&1 </dev/null &"
    sleep 5; resc 'cat /tmp/suspend.log'
    exit 0
fi

# From here on the phone
MODE=$2 N=$3 PARK=$4 SECS=$5 CABLE=$6
D=/sys/kernel/debug/pm_debug; K=/sys/module/dpll3_idle/parameters/enable; W=/sys/module/ti_sysc/parameters/wdt_in_suspend
R=/sys/class/rtc/rtc0; T=/sys/power/pm_test; F=/tmp/suspend.bin; PAD=0x48002a18; LOCK=/tmp/suspend.lock; B=$(echo /sys/class/power_supply/bq27*)
OFF=1 ALARM=$SECS WDT=1
case $MODE in
dry|ret) OFF=0 ;;
wdtret) OFF=0; ALARM=45; [ "$SECS" != 90 ] || ALARM=90 ;;
wdtoff) ALARM=45 ;;
key|usb) [ "$SECS" = 20 ] || WDT=0 ;;
long|feed) WDT=0; OFF=$((1 - CABLE)) ;;
esac
BUDGET=1; [ $WDT = 1 ] || BUDGET=$((ALARM / 25 + 2))    # one CORE OFF for each feeding
now() { cut -d' ' -f1 /proc/uptime; }
err() { echo "ERR $*"; exit 1; }
plugged() { [ "$(cat /sys/class/udc/*/state)" = configured ]; }
flash() { for v in 255 0; do for l in /sys/class/leds/*; do echo $v >"$l/brightness"; done; usleep 300000; done 2>/dev/null; }
vtcon() { for v in /sys/class/vtconsole/vtcon*; do ! grep -q 'frame buffer' "$v/name" || echo "$1" >"$v/bind"; done; } 2>/dev/null
dpms() { cat /sys/class/drm/card*-*/dpms; }
irqs() { awk -v n="$1" '$NF == n { print $2 }' /proc/interrupts; }
pad() { echo $(($(busybox devmem $PAD) & 0xffff)); }
count() { awk -F'[:,]' -v d="$1_pwrdm" -v s="$2" 'index($0, d " ") == 1 { for (i = 2; i < NF; i++) if ($i == s) print $(i + 1) }' $D/count; }
switches_off() {
    echo 0 >$D/suspend_off_budget; echo 0 >$D/core_off_budget; echo 0 >$D/enable_off_mode; [ $WDT = 1 ] || echo 0 >$D/suspend_max_sleeps
    [ ! -e $W ] || echo N >$W
    [ ! -e $T ] || echo none >$T
    echo N >$K; echo 0 >$R/wakealarm
    [ "$PARK" = 0 ] || busybox devmem $PAD 16 0x0100
    echo Y >/sys/module/printk/parameters/console_suspend
    vtcon 1
    rm -r $LOCK
} 2>/dev/null
net() {    # is the safety net as this mode wants it?
    if [ $WDT = 0 ]; then [ ! -e $W ] || [ "$(cat $W)" = N ] || err "the watchdog would reset a long sleep"; return; fi
    [ "$(cat $W)" = Y ] || err "the watchdog would stop in suspend"
    for id in "OMAP Watchdog" "TWL4030 Watchdog"; do    # with the cable out only the TWL's one resets a sleeping phone (v73 or later)
        ok=0
        for w in /sys/class/watchdog/watchdog*; do
            [ "$(cat "$w/identity")" = "$id" ] && [ "$(cat "$w/state")" = active ] && [ "$(cat "$w/timeout")" = 30 ] && ok=1
        done
        [ $ok = 1 ] || err "the $id is not running with 30 s"
    done
}

# One at a time: the end of one test would turn off the net of the other
if ! mkdir $LOCK 2>/dev/null; then
    read -r p <$LOCK/pid && kill -0 "$p" 2>/dev/null && err "another test is running"
fi
echo $$ >$LOCK/pid
trap switches_off EXIT; trap 'exit 1' INT TERM
! grep -q mmcblk /proc/mounts || err "eMMC mounted"
cap=$(cat "$B/capacity"); [ "${cap:-0}" -gt 50 ] || err "battery at $cap %, needs more than 50"
[ -e $D/suspend_off_budget ] || err "no suspend_off_budget, needs v67"
[ "$(sed 's/.*\[\(.*\)\].*/\1/' $T)" = none ] || err "pm_test is still set, or missing"
if [ $WDT = 1 ]; then [ -e $W ] || err "no wdt_in_suspend, needs v67"; echo Y >$W; else
    # The kernel feeds the watchdog for ever, so without this limit a lost alarm leaves the phone asleep (v76, 2026-12-30)
    [ -e $D/suspend_max_sleeps ] || err "no suspend_max_sleeps, a lost alarm would leave the phone asleep, needs v77"
    echo N >$W; echo $BUDGET >$D/suspend_max_sleeps
    [ "$(cat $D/suspend_max_sleeps)" = $BUDGET ] || err "suspend_max_sleeps not set"; fi
net
[ "$PARK" = 0 ] || busybox devmem $PAD 16 0x011f
want=$((0x0100)); [ "$PARK" = 0 ] || want=$((0x011f))
[ "$(pad)" = "$want" ] || err "sys_off_mode pad reads $(busybox devmem $PAD)"
M=/sys/bus/platform/drivers/omap_hsmmc; [ ! -e $M/480b4000.mmc ] || echo 480b4000.mmc >$M/unbind
echo N >/sys/module/printk/parameters/console_suspend
echo 1 >/proc/sys/kernel/panic_on_oops    # a crash restarts the phone with its log in pstore, instead of a silent hang
head -c 4000000 /dev/urandom >$F; REF=$(sha256sum <$F)

sleep_once() {    # label; the log shows this line last if the phone does not come back
    net; echo "suspend-test: $1" >/dev/kmsg
    co=$(count core OFF); cr=$(count core RET); t0=$(cat $R/since_epoch); u0=$(now)
    echo mem >/sys/power/state; rc=$?
    ma=$(cat "$B/current_now"); mv=$(cat "$B/voltage_now"); cr1=$(count core RET); t1=$(cat $R/since_epoch); s=$((t1 - t0))
}
gauge() {    # every new gauge reading in the 3 s after a wake-up: is the first one from the sleep or from waking up?
    echo "suspend-test: first gauge reading" >/dev/kmsg    # its distance to "Successfully put" is the time awake
    g=$((-ma / 1000)); out="$(now) $g"; i=0
    while [ $i -lt 30 ]; do
        usleep 100000; i=$((i + 1)); x=$((-$(cat "$B/current_now") / 1000))
        [ $x = $g ] || { g=$x; out="$out, $(now) $g"; }
    done
    echo "GAUGE $out"
}
stop() { echo "STOP: $*"; exit 1; }
check() {    # label: RAM and kernel messages after a wake-up
    dmesg | awk -v m="suspend-test: $1" 'index($0, m) { n = 0; next } { l[++n] = $0 } END { for (i = 1; i <= n; i++) print "KMSG " l[i] }' >/tmp/suspend.msg
    cat /tmp/suspend.msg
    [ "$(sha256sum <$F)" = "$REF" ] || { echo "WRONG checksum after $1, stop"; exit 1; }
    # omap_overlay.c: known, at each suspend of the display
    ! grep -E 'WARNING: |BUG: |Unhandled|Transfer while suspended' /tmp/suspend.msg | grep -v 'omapdrm/omap_overlay\.c' || stop "new kernel warning"
}

rounds() { grep -cE 'Successfully put all powerdomains|Could not enter target state' /tmp/suspend.msg; }
only_core_on() {    # with the cable in the USB controller keeps CORE on, which the kernel reports as an error
    [ "$CABLE$WDT" = 10 ] && grep -q 'Could not enter target state in pm_suspend' /tmp/suspend.msg &&
        ! grep "didn't enter target state" /tmp/suspend.msg | grep -qv '(core_pwrdm)'
}

if [ "$MODE" = dry ]; then
    for l in freezer devices platform processors core; do
        echo $l >$T; [ "$(sed 's/.*\[\(.*\)\].*/\1/' $T)" = "$l" ] || err "pm_test does not take $l"
        sleep_once "dry $l"; echo "DRY $l rc $rc, $s s"; check "dry $l"
        [ $rc = 0 ] || stop "suspend failed"
    done
    echo none >$T; echo "DONE $(now)"; exit 0
fi

# With console_suspend off each wake-up switches the text console, which lights the panel again (about 50 mA): detach it first
vtcon 0; echo 1 >/sys/class/graphics/fb0/blank; sleep 1
[ "$(dpms)" = Off ] || err "the display does not turn off"
for l in /sys/class/leds/*; do echo none >"$l/trigger"; echo 0 >"$l/brightness"; done 2>/dev/null
echo "READY $MODE, $N sleeps, pad $(busybox devmem $PAD), battery $cap %"
if [ "$CABLE" = 0 ]; then
    i=0; while plugged; do sleep 1; i=$((i + 1)); [ $i -lt 900 ] || err "cable never pulled"; done
    sleep 6; ! plugged || err "cable out only briefly"
fi
echo Y >$K
k=0 start=890 step=15
while [ $k -lt "$N" ]; do
    k=$((k + 1)); L="$MODE $k/$N"; flash; sleep 2
    c0="$(count mpu OFF) $(count core OFF) $(count per OFF) $(count core RET)"; f0=$(cat $D/secure_ram_save_fails)
    echo 0 >$R/wakealarm
    if [ "$MODE" = feed ]; then t=$(cat $R/since_epoch); i=0    # begin at a new second of the RTC
        while [ $i -lt 200 ] && [ "$(cat $R/since_epoch)" = "$t" ]; do usleep 5000; i=$((i + 1)); done; fi
    echo "+$ALARM" >$R/wakealarm; [ -n "$(cat $R/wakealarm)" ] || err "no RTC alarm, not going to sleep"
    [ $OFF = 0 ] || { echo 1 >$D/enable_off_mode; echo $BUDGET >$D/suspend_off_budget; }
    case $MODE in key) irq=twl4030_pwrbutton ;; usb) irq=twl4030_usb ;; *) irq= ;; esac
    n0=$(irqs "$irq")
    [ "$MODE" != feed ] || usleep $((start * 1000))
    ma0=$(cat "$B/current_now"); sleep_once "$L"
    echo 0 >$D/suspend_off_budget; echo 0 >$D/enable_off_mode
    gauge; ma2=$(cat "$B/current_now")
    echo "SLEEP $L rc $rc, $s s, wake irq $(cat /sys/power/pm_wakeup_irq 2>/dev/null), mA before $((-ma0 / 1000)), at wake-up $((-ma / 1000)), then $((-ma2 / 1000)), $((mv / 1000)) mV," \
        "MPU CORE PER OFF, CORE RET: $c0 -> $(count mpu OFF) $(count core OFF) $(count per OFF) $(count core RET)," \
        "display $(dpms), up $u0 -> $(now), pad $(busybox devmem $PAD)"
    check "$L"
    n=$(rounds); echo "ROUNDS $L: $n sleeps"
    if [ $WDT = 0 ]; then
        only_core_on || ! grep -q 'Could not enter target state' /tmp/suspend.msg || stop "not every sleep reached its state"
        [ $OFF = 0 ] || [ "$(count core OFF)" -ge $((co + n)) ] || stop "not every sleep had CORE OFF"
        # A wake-up that comes while the kernel goes back to sleep ends the suspend with EBUSY. Its time is checked below
        [ $rc = 0 ] || only_core_on || { [ "$n" -ge 1 ] && echo "BUSY: woken on the way back to sleep"; } || stop "suspend failed"
    else [ $rc = 0 ] || stop "suspend failed"; fi
    if [ $WDT = 0 ]; then
        [ "$s" -le $((ALARM + 3)) ] || stop "awake after $s s, long after the alarm"
        [ "$n" -ge $((s / 27)) ] || stop "fewer sleeps than feedings needed"
    fi
    if [ "$MODE" = feed ]; then
        echo "FEED $L started $start ms after the second, $n sleeps, wake irq $(cat /sys/power/pm_wakeup_irq 2>/dev/null || echo none)"
        # One sleep: the alarm came before or during the feeding. Two: after it, so start later. Close to the edge
        # between them the feeding lies 0 to 36 ms later: go through that
        if [ $step -ge 7 ]; then
            if [ "$n" -ge 2 ]; then start=$((start + step)); else start=$((start - step)); fi
            [ $start -ge 0 ] || start=0
            step=$((step / 2)); edge=$start j=0
        else j=$(((j + 1) % 7)); start=$((edge + 6 * j)); fi
    fi
    [ "$(dpms)" = Off ] || stop "the display is on again"
    grep -q 'Successfully put all powerdomains to target state' /tmp/suspend.msg || only_core_on || stop "the kernel does not say that it slept"
    [ "$(cat $D/secure_ram_save_fails)" = "$f0" ] || stop "secure RAM not saved"
    [ "$(pad)" = "$want" ] || stop "sys_off_mode pad changed"
    if [ $OFF = 1 ]; then [ "$(count core OFF)" -gt "$co" ] || stop "CORE was not OFF"
    else [ "$cr1" -gt "$cr" ] || only_core_on || stop "CORE was not in retention"; fi
    case $MODE in
    wdt*) echo "FAIL: awake after $s s, the watchdog did not reset the phone"; exit 1 ;;
    key|usb) [ "$s" -lt $((ALARM - 2)) ] || stop "only the alarm woke the phone"
        [ "$(irqs "$irq")" -gt "$n0" ] || stop "awake early, but no interrupt of $irq"
        [ "$MODE" = key ] || plugged || stop "the cable is not in" ;;
    *) [ "$s" -ge $((ALARM - 1)) ] || stop "awake after $s s, before the alarm" ;;
    esac
    [ $k = "$N" ] || [ "$CABLE" = 1 ] || ! plugged || stop "cable back early"
done
flash; flash; flash; echo "DONE $(now)"
