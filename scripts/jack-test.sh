#!/bin/sh
# Test headphone plug detection on a running Debian (v45+). The phone stays on.
# Usage: scripts/jack-test.sh MODE
#   state   jack, detection and TV-out lines, PipeWire outputs (a few seconds)
#   inject  simulated plugging, nothing plugged in, no hands needed (under a minute)
#   stress  simulated short plug bounces, nothing plugged in (about a minute)
#   rebind  remove and re-add the sound card three times, plug in or out (about 15 s)
#   plug    owner: plug in, pull out, plug in while a quiet tone plays (under a minute)
#   bt MAC  owner: the same with a paired Bluetooth speaker, which has to keep the sound
# Logs to build/hw/jack-<time>-<mode>/.
set -eu
cd "$(dirname "$0")/.."
case ${1:-} in state|inject|stress|rebind|plug) [ $# = 1 ] ;; bt) [ $# = 2 ] ;; *) false ;; esac ||
    { sed -n '3,10s/^# \{0,1\}//p' "$0" >&2; exit 2; }
ph() {
    ssh -o UserKnownHostsFile=build/reference/known_hosts_debian -o HostKeyAlias=n9-debian \
        -o ConnectTimeout=5 root@192.168.2.15 "$@"
}
OUT=build/hw/jack-$(date +%Y%m%d-%H%M%S)-$1
mkdir -p "$OUT"
ph 'uname -a; cat /sys/module/snd_soc_nokia_n9/srcversion' </dev/null >"$OUT/uname.txt"
KO=$(find "build/modules/lib/modules/$(awk 'NR==1 {print $3}' "$OUT/uname.txt")" -name 'snd-soc-nokia-n9.ko*')
[ "$(modinfo -F srcversion "$KO")" = "$(tail -n 1 "$OUT/uname.txt")" ] ||
    { echo "the loaded headphone driver is not the one in build/modules" >&2; exit 1; }
ph 'mountpoint -q /sys/kernel/debug || mount -t debugfs none /sys/kernel/debug; dmesg' </dev/null >"$OUT/dmesg-before.txt"
status=0
{ ph "timeout -k 5 110 python3 -u - $*" <scripts/jack_test.py 2>&1 || echo "exit $?" >"$OUT/failed"; } |
    tee "$OUT/log.txt"
[ ! -e "$OUT/failed" ] || status=1
if [ "$1" = plug ] && [ "$status" = 0 ]; then
    printf 'Did the sound move each time, without a loud pop? [y/N] '
    read -r answer || answer=n
    echo "by ear: $answer" >>"$OUT/log.txt"
    [ "$answer" = y ] || status=1
fi
ph dmesg </dev/null >"$OUT/dmesg-after.txt"
awk 'NR==FNR {seen[$0]=1; next} !($0 in seen)' "$OUT/dmesg-before.txt" "$OUT/dmesg-after.txt" |
    tee "$OUT/dmesg-new.txt"
! grep -qE 'WARNING|BUG|Oops|Unable to handle' "$OUT/dmesg-new.txt" || status=1
[ "$status" = 0 ] && echo "ok: $OUT" || echo "FAILED: $OUT"
exit "$status"
