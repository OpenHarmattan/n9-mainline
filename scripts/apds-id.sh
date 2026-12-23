#!/bin/sh
# Read the chip ID and revision of the N9's APDS-990x light sensor (I2C2, 0x39).
# Reads only, apart from the register address each read needs. Refuses to run if a driver or
# device owns the address, or if VAUX1 (the sensor's supply) is off: the bound touchscreen
# keeps it on.
# Run on the host with the phone in Debian: scripts/apds-id.sh
set -eu
cd "$(dirname "$0")/.."
OUT=build/hw/apds-id-$(date +%Y%m%d-%H%M%S)
mkdir -p "$OUT"
status=0
ssh -o UserKnownHostsFile=build/reference/known_hosts_debian \
    -o HostKeyAlias=n9-debian -o ConnectTimeout=5 root@192.168.2.15 \
    'timeout -k 5 30 sh -s' >"$OUT/id.txt" 2>&1 <<'EOF' || status=$?
set -eu
# The LP5521 (0x32) sits on the same bus; its name tells us the bus number.
bus=
for d in /sys/bus/i2c/devices/*-0032; do
    [ "$(cat "$d/name" 2>/dev/null)" = lp5521 ] || continue
    bus=${d##*/}
    bus=${bus%-0032}
done
[ -n "$bus" ] || { echo 'LP5521 not found, bus unknown' >&2; exit 1; }
echo "bus i2c-$bus"
[ ! -e "/sys/bus/i2c/devices/$bus-0039" ] || { echo "a device owns $bus-0039" >&2; exit 1; }
state=
for r in /sys/class/regulator/*; do
    case $(cat "$r/name" 2>/dev/null) in
        vaux1|VAUX1) state=$(cat "$r/state"); echo "VAUX1 $state $(cat "$r/microvolts")" ;;
    esac
done
[ "$state" = enabled ] || { echo 'VAUX1 not enabled' >&2; exit 1; }
[ -c "/dev/i2c-$bus" ] || modprobe i2c-dev
# Command bit 0x80 | register: 0x11 revision, 0x12 ID.
for i in 1 2 3; do
    rev=$(i2cget -y "$bus" 0x39 0x91 b)
    id=$(i2cget -y "$bus" 0x39 0x92 b)
    echo "read $i: revision $rev id $id"
done
EOF
cat "$OUT/id.txt"
echo "log: $OUT/id.txt"
exit "$status"
