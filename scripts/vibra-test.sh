#!/bin/sh
# Test the N9 vibrator on a running Debian (v42+). Logs to build/hw/vibra-<time>-<mode>/.
# Usage: scripts/vibra-test.sh MODE [--ms N] [--keep]
#   probe      no playback: device, amplifier GPIO, pads, eMMC, kernel log
#   timing     300 ms of transfers with the amplifier kept off (module loaded with amp_off=1)
#   pulse      one pulse, 20 ms unless --ms says otherwise (10 to 1000)
#   stop       800 ms effect, stopped after 200 ms
#   close      800 ms effect, device closed after 200 ms without a stop
#   interrupt  800 ms effect, client killed after 200 ms
#   repeat     200 ms, another during the rest time (dropped), another after it
# Everything from pulse on drives the motor: only with the owner holding the phone, in this
# order, and stop at the first failure. Powers the phone off afterwards unless --keep.
set -eu

# Runs on the phone. $1 is the state to print or the mode to trace.
phone() {
    what=$1 ms=$2
    T=/sys/kernel/tracing
    if [ "$what" = state ]; then
        # GPIO 182 is line 22 of the sixth bank
        awk '/^gpiochip/ {bank = /49058000\.gpio/} bank && $1 == "gpio-22" {print "amplifier", $0}' \
            /sys/kernel/debug/gpio
        for pad in 21d6 21d8 21da 21dc 21de; do
            echo "pad $pad $(busybox devmem 0x4800$pad 16)"
        done
        for disk in /sys/block/mmcblk*; do echo "readonly $(cat "$disk/ro") ${disk##*/}"; done
        echo "amp_off $(cat /sys/module/nokia_n9_vibra/parameters/amp_off)"
        echo "srcversion $(cat /sys/module/nokia_n9_vibra/srcversion)"
        for device in /sys/bus/spi/drivers/nokia-n9-vibra/spi*; do echo "spi ${device##*/}"; done
        for chip in /sys/class/gpio/gpiochip*; do
            [ "$(cat "$chip/label")" != 49058000.gpio ] || echo "gpio $(($(cat "$chip/base") + 22))"
        done
        return
    fi
    # Invoked by the EXIT trap.
    # shellcheck disable=SC2317,SC2329
    finish() {
        result=$?
        trap - EXIT
        trap '' HUP INT TERM PIPE
        set +e
        echo 0 >"$T/tracing_on"
        echo 0 >"$T/events/enable"
        if [ "$what" = timing ]; then
            modprobe -r nokia-n9-vibra && modprobe nokia-n9-vibra || result=1
        fi
        exit "$result"
    }
    trap finish EXIT
    trap 'exit 1' HUP INT TERM PIPE
    if [ "$what" = timing ]; then
        modprobe -r nokia-n9-vibra
        modprobe nokia-n9-vibra amp_off=1
        udevadm settle -t 5
    fi
    want=N
    [ "$what" != timing ] || want=Y
    [ "$(cat /sys/module/nokia_n9_vibra/parameters/amp_off)" = $want ] ||
        { echo "amp_off is not $want" >&2; exit 1; }
    echo 0 >$T/tracing_on
    echo 0 >$T/events/enable
    echo nop >$T/current_tracer
    echo mono >$T/trace_clock
    echo 4096 >$T/buffer_size_kb
    echo >$T/trace
    echo 1 >$T/events/spi/spi_transfer_start/enable
    echo 1 >$T/events/spi/spi_transfer_stop/enable
    echo 1 >$T/events/gpio/gpio_value/enable
    echo 1 >$T/tracing_on
    result=0
    # shellcheck disable=SC2086  # $ms is empty or two words
    timeout -k 2 15 python3 /run/vibra_test.py play "$what" $ms || result=$?
    # Give a wrong pulse time to show up
    sleep 1
    echo 0 >$T/tracing_on
    want=0
    [ "$what" != interrupt ] || want=137
    [ $result = $want ] || { echo "client exit status $result, expected $want" >&2; exit 1; }
}
if [ "${1:-}" = --phone ]; then
    phone "$2" "${3:-}"
    exit
fi

cd "$(dirname "$0")/.."
usage() { sed -n '3,14s/^# \{0,1\}//p' "$0" >&2; exit 2; }
MODE=${1:-}
case $MODE in probe|timing|pulse|stop|close|interrupt|repeat) shift ;; *) usage ;; esac
KEEP=0 MS=
while [ $# -gt 0 ]; do
    case $1 in
        --keep) KEEP=1 ;;
        --ms) [ "$MODE" = pulse ] && [ $# -gt 1 ] || usage
              case $2 in ''|*[!0-9]*) usage ;; esac
              MS="--ms $2"; shift ;;
        *) usage ;;
    esac
    shift
done
ph() {
    ssh -o UserKnownHostsFile=build/reference/known_hosts_debian \
        -o HostKeyAlias=n9-debian -o ConnectTimeout=5 root@192.168.2.15 "$@"
}
OUT=build/hw/vibra-$(date +%Y%m%d-%H%M%S)-$MODE
mkdir -p "$OUT"
# Invoked by the EXIT trap.
# shellcheck disable=SC2317,SC2329
cleanup() {
    result=$?
    trap - EXIT
    [ "$KEEP" = 1 ] || ph 'systemctl poweroff' >/dev/null 2>&1 || true
    if [ "$result" = 0 ]; then echo "PASS $MODE: $OUT"; else echo "FAIL $MODE: $OUT" >&2; fi
    exit "$result"
}
trap cleanup EXIT
trap 'exit 1' HUP INT TERM

FAILED=0
problem() { echo "PROBLEM: $*" | tee -a "$OUT/problems.txt" >&2; FAILED=1; }
state() {
    ph "sh -s -- --phone state" <scripts/vibra-test.sh >"$OUT/state-$1.txt"
    grep -q '^amplifier .*|power .* out lo' "$OUT/state-$1.txt" || problem "$1: amplifier GPIO not low"
    # CLK and CS1 are GPIOs, SOMI and CS0 the accelerometer interrupts
    for pad in '21d6 0x000C' '21d8 0x0008' '21da 0x0104' '21dc 0x0104' '21de 0x000C'; do
        grep -qi "^pad $pad\$" "$OUT/state-$1.txt" || problem "$1: pad not $pad"
    done
    grep -q '^readonly 1 mmcblk' "$OUT/state-$1.txt" || problem "$1: no read-only eMMC"
    ! grep -q '^readonly 0' "$OUT/state-$1.txt" || problem "$1: eMMC writable"
    grep -q '^amp_off N$' "$OUT/state-$1.txt" || problem "$1: module not in its normal mode"
}
# Kernel messages about the vibrator or its SPI bus, without the usual ones from loading it
complaints() {
    grep -E 'n9.vibra|vibrator|[mM][cC][sS][pP][iI]|spi_master|BUG:|Oops|WARNING:' "$1" |
        grep -vE ": using DT '.*' for 'power' GPIO lookup|: parsed 'power-gpios' property .* status \(0\)|input: Nokia N9 vibrator as "
}
value() { awk -v key="$1" '$1 == key {print $2}' "$OUT/state-before.txt"; }

ph 'uname -a; cat /proc/cmdline' >"$OUT/uname.txt"
ph 'mountpoint -q /sys/kernel/debug || mount -t debugfs none /sys/kernel/debug
    mountpoint -q /sys/kernel/tracing || mount -t tracefs none /sys/kernel/tracing
    cat /proc/uptime; dmesg' >"$OUT/dmesg-before.txt"
state before
BUILT=$(find build/modules/lib/modules/"$(ph uname -r)" -name nokia-n9-vibra.ko)
[ "$(modinfo -F srcversion "$BUILT")" = "$(value srcversion)" ] || problem "loaded module is not the built one"
SPI=$(value spi) GPIO=$(value gpio)
case $SPI in spi[0-9]*.[0-9]*) ;; *) problem "vibrator SPI device: '$SPI'" ;; esac
case $GPIO in ''|*[!0-9]*) problem "GPIO number: '$GPIO'" ;; esac
! complaints "$OUT/dmesg-before.txt" || problem "earlier kernel messages"
# Never play on a phone that is not as expected
[ $FAILED = 0 ] || exit 1

ph 'cat >/run/vibra_test.py' <scripts/vibra_test.py
case $MODE in probe|timing) ;; *)
    if [ -t 0 ]; then
        printf 'The motor will run (%s %s). Hold the phone, then press Enter.\n> ' "$MODE" "$MS"
        read -r _
    fi ;;
esac
ph "sh -s -- --phone $MODE '$MS'" <scripts/vibra-test.sh >"$OUT/client.txt" 2>&1 ||
    { cat "$OUT/client.txt" >&2; problem "client failed"; }
ph 'cat /sys/kernel/tracing/trace' >"$OUT/trace.txt"
state after
# shellcheck disable=SC2086  # $MS is empty or two words
python3 -I scripts/vibra_test.py check "$MODE" $MS --spi "$SPI" --gpio "$GPIO" "$OUT/trace.txt" |
    tee "$OUT/report.json"
grep -q '"problems": \[\]' "$OUT/report.json" || problem "trace check failed"
ph dmesg >"$OUT/dmesg-after.txt"
# Kernel messages since the start, by their number of lines
tail -n +"$(wc -l <"$OUT/dmesg-before.txt")" "$OUT/dmesg-after.txt" >"$OUT/dmesg-new.txt"
cat "$OUT/dmesg-new.txt"
! complaints "$OUT/dmesg-new.txt" || problem "kernel messages"
if [ -t 0 ]; then
    printf 'What did you feel or hear?\n> '
    read -r notes
    printf '%s\n' "$notes" >"$OUT/notes.txt"
fi
exit $FAILED
