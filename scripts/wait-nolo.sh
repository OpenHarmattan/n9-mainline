#!/bin/bash
# RAM-boot a kernel like boot.sh, but wait for NOLO in a loop: also catches a crash or reboot.
# Usage: [NOLO_WAIT=seconds] scripts/wait-nolo.sh [image]   (default 180 s, build/zImage-n9)
# Check that no other one is running first (pgrep -af wait-nolo): two race for the phone.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build/reference    # the test scripts keep the phone's SSH host keys there

image=${1:-build/zImage-n9}
if (( $# )); then shift; fi
flasher=external/0xFFFF/src/0xFFFF
test -s "$image"
printf 'RAM image: '
sha256sum "$image"
printf '%s\n' 'Waiting for the N9 to enter NOLO (0421:0105) on any USB port.'
deadline=$((SECONDS + ${NOLO_WAIT:-180}))
while (( SECONDS < deadline )); do
    for usb in /sys/bus/usb/devices/*-*; do
        [[ $usb == *:* ]] && continue
        { read -r vendor < "$usb/idVendor" && read -r product < "$usb/idProduct"; } 2>/dev/null || continue
        [[ $vendor == 0421 && $product == 0105 ]] || continue
        printf '%s\n' "NOLO detected on ${usb##*/}. Loading the RAM image."
        "$flasher" -m "kernel:$image" -l -b "$@" 2>&1 |
            sed -u -E 's/(serial number string: ).*/\1[redacted]/I'
        exit
    done
    sleep 0.1
done
printf '%s\n' 'Timed out waiting for NOLO.' >&2
exit 1
