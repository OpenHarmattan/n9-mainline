#!/bin/sh
# Does the phone always come back after a reboot? RAM-boots IMAGE, resets it once with sysrq-b, then
# reboots COUNT times (RESCUE image).
# Usage: scripts/reboot-test.sh IMAGE [COUNT]      (default 10; then plug in the powered-off phone)
# Every round ends in one of:
#   NOLO       NOLO's USB mode came up and the image was loaded again
#   HARMATTAN  the phone skipped it and started its flashed system: power-cycle by hand
#   DEAD       nothing on USB for BACK seconds: do not load TWL sleep scripts on such a kernel
# sysrq-b comes first because the watchdogs still run then: if the reset hangs, they save the phone after 30 s
# or more. That shows as a round longer than SLOW seconds, and the test stops. An orderly reboot stops the
# watchdogs, so there a hang means DEAD until someone holds the power key.
# Log: build/hw/reboot-DATE-TIME/log.txt. Exit: 0 all NOLO, 3 HARMATTAN, 4 DEAD, 5 no or wrong boot after NOLO,
# 6 slow sysrq-b.
# Set by scripts/test_reboot.sh only: WAITER, USB, OUT, BACK, SLOW, UP.
# shellcheck disable=SC2016  # single-quoted text is meant to expand on the phone
set -eu
cd "$(dirname "$0")/.."
[ -s "${1:-}" ] || { sed -n '2,14p' "$0"; exit 2; }
IMAGE=$1 COUNT=${2:-10}
WAITER=${WAITER:-scripts/wait-nolo.sh} USB=${USB:-/sys/bus/usb/devices} BACK=${BACK:-180} SLOW=${SLOW:-25} UP=${UP:-90}
OUT=${OUT:-build/hw/reboot-$(date +%Y%m%d-%H%M%S)}
if pgrep -f 'wait-nolo\.sh' >/dev/null; then echo "another wait-nolo.sh is running: stop it first" >&2; exit 2; fi
mkdir -p "$OUT"
W=
trap '[ -z "$W" ] || kill "$W" 2>/dev/null || true' EXIT
trap 'exit 1' HUP INT TERM
say() { echo "$*" | tee -a "$OUT/log.txt"; }
on_phone() {
    ssh -o UserKnownHostsFile=build/reference/known_hosts -o HostKeyAlias=n9-rescue \
        -o ConnectTimeout=3 -o BatchMode=yes root@192.168.2.15 "$@"
}
# PRM_RSTST tells what reset the chip, unless NOLO has cleared it: 0x01 power on, 0x02 software, 0x10 watchdog
state() {
    on_phone 'echo "$(cat /proc/sys/kernel/random/boot_id) $(uname -r) up $(cut -d. -f1 /proc/uptime) rstst $(devmem 0x48307258 2>/dev/null || echo unknown)"'
}
wait_up() {     # sets S
    end=$(($(date +%s) + UP))
    while [ "$(date +%s)" -lt "$end" ]; do
        S=$(state 2>/dev/null) && [ -n "$S" ] && return
        sleep 1
    done
    return 1
}
other_nokia() { # a Nokia device that is not NOLO
    for d in "$USB"/*-*; do
        [ "$(cat "$d/idVendor" 2>/dev/null)" = 0421 ] || continue
        p=$(cat "$d/idProduct" 2>/dev/null) || continue
        [ "$p" = 0105 ] || { echo "0421:$p"; return; }
    done
}
say "image $IMAGE, $(sha256sum "$IMAGE" | cut -c1-16), $COUNT reboots"
echo "Plug in the powered-off phone."
NOLO_WAIT=600 "$WAITER" "$IMAGE" >>"$OUT/waiter.txt" 2>&1 || { say "no NOLO at the start"; exit 1; }
wait_up || { say "no SSH $UP s after the first boot"; exit 5; }
say "start: $S"
slow=0
one_round() {   # NAME, the command on the phone
    old=${S%% *}
    NOLO_WAIT=$BACK "$WAITER" "$IMAGE" >>"$OUT/waiter.txt" 2>&1 & W=$!
    on_phone "$2" || true
    t0=$(date +%s) end=$(($(date +%s) + BACK))
    while kill -0 "$W" 2>/dev/null; do
        other=$(other_nokia)
        [ -z "$other" ] || { say "$1: HARMATTAN ($other) after $(($(date +%s) - t0)) s"; exit 3; }
        [ "$(date +%s)" -lt "$end" ] || break
        sleep 0.2
    done
    t=$(($(date +%s) - t0))
    if kill -0 "$W" 2>/dev/null || ! wait "$W"; then say "$1: DEAD, nothing for $t s"; exit 4; fi
    W=
    wait_up || { say "$1: NOLO after $t s, but no SSH in $UP s"; exit 5; }
    [ "${S%% *}" != "$old" ] || { say "$1: same boot ID, it never rebooted"; exit 5; }
    note=
    if [ "$t" -gt "$SLOW" ]; then slow=$((slow + 1)) note=" SLOW, maybe a watchdog"; fi
    say "$1: NOLO after $t s$note; $S"
}
one_round sysrq-b ': do_sysrq; (sleep 1; echo b >/proc/sysrq-trigger) >/dev/null 2>&1 </dev/null &'
[ "$slow" = 0 ] || { say "sysrq-b was SLOW: the reset may hang, no orderly reboots"; exit 6; }
i=0
while [ "$i" -lt "$COUNT" ]; do
    i=$((i + 1))
    one_round "round $i" ': do_reboot; (sleep 1; reboot) >/dev/null 2>&1 </dev/null &'
done
say "SUMMARY: sysrq-b and $i of $COUNT reboots NOLO, $slow slow; in $OUT"
