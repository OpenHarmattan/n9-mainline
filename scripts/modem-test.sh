#!/bin/sh
# Test the modem through oFono on a running v46+ Debian. The modem is off afterwards.
# Usage: scripts/modem-test.sh MODE [--keep] [--count N] [--outgoing]     --keep leaves the modem on
#   probe     no SIM needed: switch on, identify, switch off
#   cycle     no SIM needed: switch on and off, 10 times
#   idle      no SIM needed: battery current with the modem off, on, off (asks to stop charging)
#   sim       owner: unlock the SIM. One PIN attempt, none after a failed one
#   network   radio on, 2G only, register. This and all below need 50 % battery
#   idle-net  as idle, with the modem registered
#   sms       owner: receive one message. With --outgoing also send one (charged)
#   sms-late  owner: receive a message after 4 quiet minutes
#   data      owner: a small download over mobile data, everything off again
#   call      owner: answer a call, no sound. With --outgoing also ring the other phone
#   link      no SIM needed: 100 test frames over the speech link. Needs v48
#   call-sound  owner: answer a call with sound, a minute or until the other side hangs up
#   off       switch the modem off
# Owner modes ask questions: run them in a terminal. Logs, without private data, go to
# build/hw/modem-<time>-<mode>/.
set -eu
cd "$(dirname "$0")/.."
case ${1:-} in
probe|cycle|idle|sim|network|idle-net|sms|sms-late|data|call|link|call-sound|off) MODE=$1; shift ;;
*) sed -n '3,18s/^# \{0,1\}//p' "$0" >&2; exit 2 ;;
esac
for a in "$@"; do
    case $a in --keep|--count|--outgoing|[1-9]|[1-9][0-9]) ;; *) echo "unknown option: $a" >&2; exit 2 ;; esac
done
O="-o UserKnownHostsFile=build/reference/known_hosts_debian -o HostKeyAlias=n9-debian -o ConnectTimeout=5"
ph() {
    # shellcheck disable=SC2086,SC2029  # $O holds several options
    ssh $O root@192.168.2.15 "$@"
}
OUT=build/hw/modem-$(date +%Y%m%d-%H%M%S)-$MODE
mkdir -p "$OUT"
# shellcheck disable=SC2016  # expanded on the phone
{ ph 'uname -a; for r in /sys/block/mmcblk*/ro; do echo "$r $(cat "$r")"; done; ls /dev/cmt/ | grep cmt_
      mountpoint -q /sys/kernel/debug || mount -t debugfs none /sys/kernel/debug
      mkdir -p -m 700 /run/n9-modem' </dev/null; } >"$OUT/phone.txt"
! grep -q '/ro 0$' "$OUT/phone.txt" || { echo "the eMMC is writable, stopping" >&2; exit 1; }
[ "$(grep -c '^cmt_' "$OUT/phone.txt")" = 3 ] || { echo "no modem lines under /dev/cmt" >&2; exit 1; }
ph 'cat >/run/n9-modem/modem_test.py' <scripts/modem_test.py
ph dmesg </dev/null >"$OUT/dmesg-before.txt"
T=; [ ! -t 0 ] || T=-t
status=0
# shellcheck disable=SC2086,SC2029
ssh $T $O root@192.168.2.15 "python3 -I -u /run/n9-modem/modem_test.py $MODE $* --log /run/n9-modem/log" ||
    status=1
ph 'cat /run/n9-modem/log; rm -f /run/n9-modem/log' </dev/null >"$OUT/log.txt"
ph dmesg </dev/null >"$OUT/dmesg-after.txt"
awk 'NR==FNR {seen[$0]=1; next} !($0 in seen)' "$OUT/dmesg-before.txt" "$OUT/dmesg-after.txt" >"$OUT/dmesg-new.txt"
grep -vE "state|Wake test|Data .X id|pending TX|CMT O" "$OUT/dmesg-new.txt" || true
! grep -qE 'WARNING|BUG|Oops|Unable to handle|In-band|scheduling while atomic' "$OUT/dmesg-new.txt" ||
    { echo "new kernel errors"; status=1; }
# One link error can come with the modem's first power-up. "Watchdog triggered" about 2 s after
# switching off is normal: the modem is gone before the last message is answered.
n=$(grep -c 'SSI error' "$OUT/dmesg-new.txt" || true)
[ "$n" -le 1 ] || { echo "$n link errors"; status=1; }
[ "$status" = 0 ] && echo "ok: $OUT" || echo "FAILED: $OUT"
exit $status
