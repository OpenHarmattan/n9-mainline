#!/bin/sh
# One short display test session on the N9's rescue system (Phase 2, FRAMEDONE timeouts).
# Usage: scripts/display-test.sh [--keep]
#   Boot the rescue image first (scripts/boot.sh build/zImage-n9-v9-rescue) and wait for SSH.
#   --keep: leave the phone running at the end (default: blank the panel, then poweroff -f).
#
# What it does, in this order, with the owner asked what the screen shows at each step:
#   1. copies build/modules in, starts netconsole to the host, mounts debugfs, enables the DSI and
#      panel dev_dbg() messages;
#   2. loads omapdrm (n9_cm_preframe=0: mainline's BTA before each frame) and panel-dsi-cm, kicks
#      the deferred DSI encoder, dumps omapdss debugfs (DISPC/DSI registers, clocks, IRQs);
#   3. tries n9_cm_preframe 1 (NOP+BTA), 2 (DCS window), 3 (both), each with a console write
#      to force an update, and counts the "Framedone not received" errors after each;
#   4. blanks the panel through fbdev (DRM disable: display off, sleep in, supplies off), then
#      powers the phone off.
# Everything lands in build/hw/display-<time>/ (netconsole log, dmesg, debugfs dumps, notes).
set -eu
cd "$(dirname "$0")/.."
KEEP=0; [ "${1:-}" = --keep ] && KEEP=1
OUT=build/hw/display-$(date +%Y%m%d-%H%M%S)
mkdir -p "$OUT"
SSH="ssh -o UserKnownHostsFile=build/reference/known_hosts -o HostKeyAlias=n9-rescue -o ConnectTimeout=5 root@192.168.2.15"
log() { echo "$(date +%T) $*" | tee -a "$OUT/notes.txt"; }
ask() { printf '%s\n> ' "$1"; read -r a; echo "$(date +%T) Q: $1 A: $a" >>"$OUT/notes.txt"; }
ph() { $SSH "$@"; }

$SSH true || { echo "no SSH to the rescue system (boot build/zImage-n9-v9-rescue first)" >&2; exit 1; }
ph 'uname -r; cat /proc/cmdline' | tee "$OUT/uname.txt"
grep -q 'n9.nfsroot=' "$OUT/uname.txt" && { echo "this is not the rescue image" >&2; exit 1; }
[ "$(ph uname -r)" = "$(ls build/modules/lib/modules)" ] || { echo "kernel/modules mismatch" >&2; exit 1; }

# Host side of netconsole: the interface holding 192.168.2.14.
IF=$(ip -o -4 addr show | awk '$4 ~ /^192\.168\.2\.14\// {print $2; exit}')
[ -n "$IF" ] || { echo "no host interface with 192.168.2.14" >&2; exit 1; }
HOSTMAC=$(cat /sys/class/net/"$IF"/address)
ncat -u -l -k 6666 >"$OUT/netconsole.log" &
NC=$!
DONE=0
# On any failure: still blank the panel and power off (burn-in), unless --keep.
cleanup() {
    if [ $DONE = 0 ] && [ $KEEP = 0 ]; then
        echo "aborted: blanking and powering off" >&2
        ph 'echo 4 >/sys/class/graphics/fb0/blank 2>/dev/null; sleep 1; poweroff -f' >/dev/null 2>&1 || true
    fi
    kill "$NC" 2>/dev/null || true
}
trap cleanup EXIT INT TERM

log "1. modules, netconsole ($IF $HOSTMAC), debugfs"
tar -C build/modules/lib/modules -cf - . | ph 'mkdir -p /lib/modules && tar -C /lib/modules -xf -'
ph "dmesg -n 8; modprobe netconsole netconsole=6665@192.168.2.15/usb0,6666@192.168.2.14/$HOSTMAC
    mountpoint -q /sys/kernel/debug || mount -t debugfs none /sys/kernel/debug"

log "2. load omapdrm (n9_cm_preframe=0) + panel-dsi-cm"
ph 'modprobe omapdrm n9_cm_preframe=0 &&
    echo "file dsi.c +p; file panel-dsi-cm.c +p" >/sys/kernel/debug/dynamic_debug/control
    modprobe panel-dsi-cm; sleep 2
    if grep -q 4804fc00.encoder /sys/kernel/debug/devices_deferred 2>/dev/null; then
        echo "kicking deferred 4804fc00.encoder"; echo 4804fc00.encoder >/sys/bus/platform/drivers_probe
    fi' 2>&1 | tee -a "$OUT/notes.txt"
sleep 8
dump() {
    ph 'cd /sys/kernel/debug/omapdss 2>/dev/null && for f in *; do echo "=== $f"; cat "$f"; done' \
        >"$OUT/omapdss-$1.txt" 2>&1 || true
    ph dmesg >"$OUT/dmesg-$1.txt" 2>&1 || true
}
dump 2-loaded
fd() { grep -c 'Framedone not received' "$OUT/dmesg-$1.txt" || true; }
log "after load: $(fd 2-loaded) framedone timeouts, WARNs: $(grep -c 'WARNING:' "$OUT/dmesg-2-loaded.txt" || true)"
ask "Screen now? (NOLO disclaimer / black / garbage / stripe / console text / other)"

for P in 1 2 3; do
    log "3. n9_cm_preframe=$P"
    ph "echo $P >/sys/module/omapdrm/parameters/n9_cm_preframe; echo 'n9 preframe $P' >/dev/tty1; sleep 3"
    dump "3-pre$P"
    log "preframe $P: $(fd "3-pre$P") framedone timeouts in total"
    ask "Screen now, with preframe $P?"
done

log "4. blank"
ph 'echo 4 >/sys/class/graphics/fb0/blank; sleep 3' 2>&1 | tee -a "$OUT/notes.txt" || true
dump 4-blanked
ask "Screen after blanking? (dark / still lit)"

if [ $KEEP = 0 ]; then
    log "powering off"
    ph 'poweroff -f' >/dev/null 2>&1 || true
fi
DONE=1
sleep 2
log "done: $OUT"
