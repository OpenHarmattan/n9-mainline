#!/bin/sh
# Test the N9 LP5521 with the owner watching. Each phone-side run has a
# deadline and its own cleanup, including when the SSH connection drops.
set -eu

phone_test() {
    sys=$1
    stage=$2
    led=
    chip=
    for candidate in "$sys"/class/leds/*; do
        parent=$(readlink -f "$candidate/device") || continue
        case ${parent##*/} in *-0032) ;; *) continue ;; esac
        [ "$(readlink -f "$sys/bus/i2c/devices/${parent##*/}")" = "$parent" ] || continue
        [ "$(cat "$parent/name")" = lp5521 ] || continue
        [ -z "$led" ] || { echo 'multiple LP5521 LED channels' >&2; exit 1; }
        led=$candidate
        chip=$parent
    done
    [ -n "$led" ] || { echo 'N9 LP5521 LED missing' >&2; exit 1; }
    if [ "$stage" = reload ]; then
        modprobe -r leds-lp5521
        [ ! -e "$led" ] || { echo "LED still registered after unload" >&2; exit 1; }
        modprobe leds-lp5521
        [ -e "$led" ] || { echo "LED missing after reload" >&2; exit 1; }
        return
    fi
    for attr in brightness trigger led_current max_current max_brightness; do
        [ -e "$led/$attr" ] || { echo "Missing $led/$attr" >&2; exit 1; }
    done
    for attr in engine1_mode engine1_load run_engine selftest; do
        [ -e "$chip/$attr" ] || { echo "Missing $chip/$attr" >&2; exit 1; }
    done
    if [ "$(cat "$led/max_current")" != 50 ] || [ "$(cat "$led/led_current")" != 50 ] ||
        [ "$(cat "$led/max_brightness")" != 255 ]; then
        echo 'Unexpected LED limits' >&2
        exit 1
    fi
    echo "LED $led on $chip; current $(cat "$led/led_current") (0.1 mA units), clock $(cat "$chip/selftest")"
    [ "$(cat "$chip/selftest")" = OK ] || exit 1
    off() {
        failed=0
        echo none > "$led/trigger" || failed=1
        echo disabled > "$chip/engine1_mode" || failed=1
        echo 0 > "$chip/run_engine" || failed=1
        echo 0 > "$led/brightness" || failed=1
        return "$failed"
    }
    # Invoked by the EXIT trap.
    # shellcheck disable=SC2317,SC2329
    cleanup() {
        result=$?
        trap - EXIT
        trap '' HUP INT TERM PIPE
        # Try all cleanup operations even if an attribute disappears.
        set +e
        off || result=1
        exit "$result"
    }
    trap cleanup EXIT
    trap 'exit 1' HUP INT TERM PIPE
    bright() {
        echo "Brightness $1"
        echo "$1" > "$led/brightness"
        sleep 3
    }
    blink() {
        echo 'Timer: 500 ms on / 500 ms off'
        echo 128 > "$led/brightness"
        echo timer > "$led/trigger"
        echo 500 > "$led/delay_on"
        echo 500 > "$led/delay_off"
        sleep 6
        off
    }
    off
    case $stage in
        blink) blink ;;
        sequence)
            bright 0
            bright 16
            bright 128
            blink
            bright 0
            # TI LP5521 datasheet, sections 7.5.3.1, 7.5.3.2 and 7.5.3.5:
            # SET PWM 0, four pairs of 128-step ramps at 16/2048 s per
            # step (1 s per ramp), then END with PWM reset. PWM stays
            # in 0..128 and the program ends on its own after ~8 s.
            program='40 00 10 7f 10 ff 10 7f 10 ff 10 7f 10 ff 10 7f 10 ff c8 00'
            echo "Breathing program: $program"
            echo load > "$chip/engine1_mode"
            echo "$program" > "$chip/engine1_load"
            echo run > "$chip/engine1_mode"
            sleep 7
            echo 'Engine stopped; direct brightness 128 should work again'
            echo disabled > "$chip/engine1_mode"
            bright 128
            off
            bright 0
            ;;
        *) exit 2 ;;
    esac
}

# Internal entry point for the bounded SSH command and fake-sysfs test.
if [ "${1:-}" = --phone ]; then
    phone_test "$2" "$3"
    exit
fi

cd "$(dirname "$0")/.."
KEEP=0
case ${1:-} in
    --keep) KEEP=1 ;;
    '') ;;
    *) echo "Usage: $0 [--keep]" >&2; exit 2 ;;
esac
ph() {
    ssh -o UserKnownHostsFile=build/reference/known_hosts_debian \
        -o HostKeyAlias=n9-debian -o ConnectTimeout=5 root@192.168.2.15 "$@"
}
OUT=build/hw/led-$(date +%Y%m%d-%H%M%S)
mkdir -p "$OUT"
ph 'uname -a; cat /proc/cmdline' > "$OUT/uname.txt"
cleanup_host() {
    if [ "$KEEP" = 0 ]; then
        ph 'systemctl poweroff' >/dev/null 2>&1 || true
    fi
}
trap cleanup_host EXIT
trap 'exit 1' HUP INT TERM
ph 'set -e; modprobe leds-lp5521; modprobe ledtrig-timer; dmesg' > "$OUT/dmesg-start.txt"
check_modules() {
    release=$(ph uname -r)
    for module in leds-lp5521 leds-lp55xx-common; do
        built=build/modules/lib/modules/$release/kernel/drivers/leds/$module.ko
        want=$(modinfo -F srcversion "$built")
        have=$(ph "cat /sys/module/$(printf '%s' "$module" | tr - _)/srcversion")
        if [ -z "$want" ] || [ "$want" != "$have" ]; then
            echo "$module source version mismatch: loaded $have, built $want" >&2
            return 1
        fi
        printf '%s %s\n' "$module" "$have"
    done
}
check_modules > "$OUT/modules.txt"
run() {
    echo "Running $1; watch the notification LED. Log: $OUT/$2.log"
    # Display each stage as it happens while preserving the remote exit status.
    status_file=$OUT/$2.status
    (
        result=0
        ph "timeout -k 5 40 sh -s -- --phone /sys $1" < scripts/led-test.sh || result=$?
        printf '%s\n' "$result" > "$status_file"
    ) 2>&1 | tee "$OUT/$2.log"
    [ "$(cat "$status_file")" = 0 ]
}
printf 'Observe the initial glow before the first test, then press Enter.\n> '
read -r initial_glow
printf 'Initial glow: %s\n' "$initial_glow" > "$OUT/notes.txt"
printf 'Sequence: off (3 s), dim (3 s), brighter (3 s), blink (6 s), off (3 s), breathing (7 s), direct brightness (3 s), off (3 s).\n'
run sequence first
printf 'Record the brightness, timer, breathing and direct control observations.\n> '
read -r observations
printf '%s\n' "$observations" >> "$OUT/notes.txt"
run reload module-reload
check_modules >> "$OUT/modules.txt"
run sequence reload
printf 'Record observations after reload.\n> '
read -r observations
printf '%s\n' "$observations" >> "$OUT/notes.txt"
# Interrupt a blink on the phone and verify the resulting off state.
if ph 'timeout -k 5 2 sh -s -- --phone /sys blink' < scripts/led-test.sh > "$OUT/interruption.log" 2>&1; then
    echo 'Blink unexpectedly completed without interruption' >&2
    exit 1
else
    status=$?
    [ "$status" = 124 ] || exit "$status"
fi
grep -q '^Timer: 500 ms on / 500 ms off' "$OUT/interruption.log"
# Expand variables on the phone.
# shellcheck disable=SC2016
ph 'for e in /sys/class/leds/*; do
        p=$(readlink -f "$e/device")
        case "$p" in *-0032) [ "$(cat "$p/name")" = lp5521 ] || continue;
            cat "$e/brightness" "$e/trigger" "$p/engine1_mode";
            [ "$(cat "$e/brightness")" = 0 ] && grep -q "\[none\]" "$e/trigger" && [ "$(cat "$p/engine1_mode")" = disabled ] && exit 0 ;;
        esac
    done; exit 1' > "$OUT/interruption-state.txt"
ph dmesg > "$OUT/dmesg-end.txt"
echo "Done: $OUT"
