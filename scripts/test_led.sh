#!/bin/sh
# Exercise the phone-side runner without a phone or writable real sysfs.
set -eu
cd "$(dirname "$0")/.."
RUNNER=$PWD/scripts/led-test.sh
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
trap 'exit 1' HUP INT TERM
SYS=$TMP/sys
CHIP=$SYS/devices/i2c-1/1-0032
LED=$CHIP/leds/white:status
OTHER=$SYS/devices/other/leds/other
mkdir -p "$LED" "$OTHER" "$SYS/class/leds" "$SYS/bus/i2c/devices"
ln -s "$CHIP" "$SYS/bus/i2c/devices/1-0032"
ln -s "$CHIP" "$LED/device"
ln -s "$LED" "$SYS/class/leds/white:status"
ln -s "$OTHER" "$SYS/class/leds/other"
ln -s "$SYS/devices/other" "$OTHER/device"
printf 'lp5521\n' > "$CHIP/name"
printf 'OK\n' > "$CHIP/selftest"
printf '50\n' > "$LED/led_current"
printf '50\n' > "$LED/max_current"
printf '255\n' > "$LED/max_brightness"
printf 'disabled\n' > "$CHIP/engine1_mode"
for attr in brightness trigger delay_on delay_off; do
    printf '0\n' > "$LED/$attr"
    printf 'untouched\n' > "$OTHER/$attr"
done
# Missing load attribute must fail before starting a pattern.
if sh "$RUNNER" --phone "$SYS" blink; then
    echo 'missing engine1_load accepted' >&2
    exit 1
fi
touch "$CHIP/engine1_load" "$CHIP/run_engine"
# Start the bounded blink, wait until active, then interrupt the process group.
timeout 2 sh "$RUNNER" --phone "$SYS" blink > "$TMP/blink.log" 2>&1 &
PID=$!
for _ in 1 2 3 4 5 6 7 8 9 10; do
    [ "$(cat "$LED/trigger")" = timer ] && break
    sleep 0.1
done
[ "$(cat "$LED/trigger")" = timer ]
if wait "$PID"; then
    echo 'interrupted blink returned success' >&2
    exit 1
fi
[ "$(cat "$LED/trigger")" = none ]
[ "$(cat "$LED/brightness")" = 0 ]
[ "$(cat "$CHIP/engine1_mode")" = disabled ]
for attr in brightness trigger delay_on delay_off; do
    [ "$(cat "$OTHER/$attr")" = untouched ]
done
echo 'LED selection, missing attributes and interrupted blink cleanup passed'
