#!/bin/sh
# Test the N9's light and proximity sensor on a running Debian (v44+). The phone stays on.
# Usage: scripts/als-test.sh MODE
#   info            driver, settings and 20 fast reads (a few seconds)
#   light           owner: cover, room, lamp, cover (about 35 s)
#   prox            owner: hand at several distances, then a lamp (about 45 s)
#   bright          owner: a torch at the glass, for the low gains (about 25 s)
#   event NEAR FAR  owner: hand to the glass and away for 20 s, with these thresholds
#   idle            the chip suspends when unused, stays on for an event (about 12 s)
#   reload          module reload, idle and with an event armed (about 10 s)
# Logs to build/hw/als-<time>-<mode>/.
set -eu
cd "$(dirname "$0")/.."
case ${1:-} in
    info|light|prox|bright|idle|reload) [ $# = 1 ] ;;
    event) [ $# = 3 ] ;;
    *) false ;;
esac || { sed -n '3,10s/^# \{0,1\}//p' "$0" >&2; exit 2; }
ph() {
    ssh -o UserKnownHostsFile=build/reference/known_hosts_debian -o HostKeyAlias=n9-debian \
        -o ConnectTimeout=5 root@192.168.2.15 "$@"
}
OUT=build/hw/als-$(date +%Y%m%d-%H%M%S)-$1
mkdir -p "$OUT"
ph 'uname -a; cat /sys/module/tsl2772/srcversion' </dev/null >"$OUT/uname.txt"
KO=$(find "build/modules/lib/modules/$(awk 'NR==1 {print $3}' "$OUT/uname.txt")" -name 'tsl2772.ko*')
[ "$(modinfo -F srcversion "$KO")" = "$(tail -n 1 "$OUT/uname.txt")" ] ||
    { echo "the loaded tsl2772 is not the one in build/modules" >&2; exit 1; }
ph dmesg </dev/null >"$OUT/dmesg-before.txt"
status=0
{ ph "timeout -k 5 90 python3 -u - $*" <scripts/als_test.py 2>&1 || echo "exit $?" >"$OUT/failed"; } |
    tee "$OUT/log.txt"
[ ! -e "$OUT/failed" ] || status=1
ph dmesg </dev/null >"$OUT/dmesg-after.txt"
awk 'NR==FNR {seen[$0]=1; next} !($0 in seen)' "$OUT/dmesg-before.txt" "$OUT/dmesg-after.txt" |
    tee "$OUT/dmesg-new.txt"
[ "$status" = 0 ] && echo "ok: $OUT" || echo "FAILED: $OUT"
exit "$status"
