#!/bin/sh
# What does the modem draw with the cable out? Boots the RESCUE image and runs power-log.sh modem.
# Usage: scripts/modem-unplugged.sh [IMAGE]    (default build/zImage-n9-v46a-rescue2)
# Start it with the phone off, then plug the phone in. Unplug the cable when told to (desktop
# notification), plug it back in after 90 s. The phone switches off at the end.
set -eu
cd "$(dirname "$0")/.."
IMAGE=${1:-build/zImage-n9-v46a-rescue2}
r() {
    # shellcheck disable=SC2029
    ssh -o UserKnownHostsFile=build/reference/known_hosts -o HostKeyAlias=n9-rescue \
        -o ConnectTimeout=3 -o BatchMode=yes root@192.168.2.15 "$@" </dev/null
}
LOG=build/hw/load-$(date +%Y%m%d-%H%M%S).log
echo "plug the phone in"
NOLO_WAIT=${NOLO_WAIT:-1800} build/reference/wait-nolo.sh "$IMAGE" >"$LOG" 2>&1 || { echo "not loaded, see $LOG" >&2; exit 1; }
! grep -qi failed "$LOG" || { echo "transfer failed, see $LOG" >&2; exit 1; }
i=0; until r true 2>/dev/null; do i=$((i + 1)); [ $i -lt 40 ] || { echo "no SSH" >&2; exit 1; }; sleep 2; done
r 'uname -v; echo "modem line $(cat /sys/bus/hsi/devices/n9-modem/cmt_en/value)"'
scripts/power-log.sh modem
notify-send N9 "Unplug the cable now, plug it back in after 90 seconds" 2>/dev/null || true
echo ">>> unplug the cable now, plug it back in after 90 seconds"
while r true 2>/dev/null; do sleep 2; done; echo "cable out $(date +%T)"
until r true 2>/dev/null; do sleep 3; done; echo "cable back $(date +%T)"
scripts/power-log.sh fetch
r 'cat /sys/bus/hsi/devices/n9-modem/cmt_en/value; poweroff'
