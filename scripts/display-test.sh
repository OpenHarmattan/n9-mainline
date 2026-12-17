#!/bin/sh
# One short display test session on the N9's rescue system (Phase 2).
# Usage: scripts/display-test.sh [--keep]
#   Boot the rescue image first (scripts/boot.sh build/zImage-n9-v14-rescue) and wait for SSH.
#   --keep: leave the phone running at the end (default: blank the panel, then poweroff -f).
#
# What it does, in this order, with the owner asked what the screen shows at each step:
#   1. copies build/modules in, starts netconsole to the host, mounts debugfs. The console
#      loglevel and dynamic debug are left alone: WARN traces and dsi.c debug over netconsole
#      flooded the console and stalled SSH before (v10/v11);
#   2. since v14 the display is built in and already up from boot: checks the boot log (panel
#      enable, deferred DSI encoder bound, vblank and Framedone timeouts). On an older modular
#      image it loads omapdrm and panel-dsi-cm and kicks the deferred DSI encoder instead;
#   3. writes 40 lines to the console and times them (each took >= 1 s with the vblank WARN);
#   4. colour check: red, green, blue and white bars, top to bottom, written straight to fb0;
#   5. blank, then unblank (hung in v10), then blank again; then powers the phone off.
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

$SSH true || { echo "no SSH to the rescue system (boot build/zImage-n9-v14-rescue first)" >&2; exit 1; }
ph 'uname -a; cat /proc/cmdline' | tee "$OUT/uname.txt"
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

dump() {
    ph 'cd /sys/kernel/debug/omapdss 2>/dev/null && for f in *; do echo "=== $f"; cat "$f"; done' \
        >"$OUT/omapdss-$1.txt" 2>&1 || true
    ph dmesg >"$OUT/dmesg-$1.txt" 2>&1 || true
}
count() { grep -c "$1" "$OUT/dmesg-$2.txt" || true; }
summary() {
    log "$1: WARNs $(count 'WARNING:' "$1"), vblank timeouts $(count 'vblank wait timed out' "$1")," \
        "Framedone timeouts $(count 'Framedone not received' "$1"), DSI errors $(count 'ACK with ERROR\|failed' "$1")"
}

log "1. modules, netconsole ($IF $HOSTMAC), debugfs"
tar -C build/modules/lib/modules -cf - . | ph 'mkdir -p /lib/modules && tar -C /lib/modules -xf -'
ph "modprobe netconsole netconsole=6665@192.168.2.15/usb0,6666@192.168.2.14/$HOSTMAC
    mountpoint -q /sys/kernel/debug || mount -t debugfs none /sys/kernel/debug"

log "2. display: built in (check the boot) or load the modules"
ph 'if [ -e /sys/class/graphics/fb0 ]; then
        echo "display built in, fb0 present at boot"
    else
        modprobe omapdrm && modprobe panel-dsi-cm; sleep 2
    fi
    if grep -q 4804fc00.encoder /sys/kernel/debug/devices_deferred 2>/dev/null; then
        echo "DSI encoder still deferred: kicking 4804fc00.encoder"
        echo 4804fc00.encoder >/sys/bus/platform/drivers_probe; sleep 8
    fi' 2>&1 | tee -a "$OUT/notes.txt"
dump 2-loaded
summary 2-loaded
ph 'cat /sys/class/backlight/*/brightness; cd /sys/class/graphics/fb0 &&
    echo "fb0: $(cat virtual_size) stride $(cat stride) bpp $(cat bits_per_pixel) blank $(cat blank 2>/dev/null)"' \
    2>&1 | tee -a "$OUT/notes.txt"
ask "Screen now? (console text / black / garbage / other)"

log "3. 40 console lines, timed"
ph 'a=$(cut -d" " -f1 /proc/uptime)
    i=0; while [ $i -lt 40 ]; do echo "n9 console line $i" >/dev/tty1; i=$((i+1)); done
    sleep 2; b=$(cut -d" " -f1 /proc/uptime); echo "40 lines + 2 s sleep: $a -> $b"' 2>&1 | tee -a "$OUT/notes.txt"
dump 3-lines
summary 3-lines
ask "Did the 40 lines scroll by quickly? Screen now?"

log "4. colour bars"
# fbcon would draw over the bars; unbind it from the framebuffer for the test.
ph 'for c in /sys/class/vtconsole/vtcon*; do grep -q "frame buffer" $c/name && echo 0 >$c/bind; done; true'
GEOM=$(ph 'cd /sys/class/graphics/fb0 && echo $(cat virtual_size | tr , " ") $(cat stride) $(cat bits_per_pixel)')
log "fb0 geometry: $GEOM (width height stride bpp)"
# shellcheck disable=SC2086
python3 -I - $GEOM >"$OUT/bars.raw" <<'EOF'
import sys
w, h, stride, bpp = map(int, sys.argv[1:5])
assert bpp == 32, f"unexpected bpp {bpp}"
# XRGB8888, little endian: bytes B, G, R, X.
colours = [(255, 0, 0), (0, 255, 0), (0, 0, 255), (255, 255, 255)]
out = bytearray()
for y in range(h):
    r, g, b = colours[min(y * len(colours) // h, len(colours) - 1)]
    row = bytes((b, g, r, 0)) * w
    out += row + bytes(stride - len(row))
sys.stdout.buffer.write(out)
EOF
ph 'cat >/dev/fb0' <"$OUT/bars.raw"
sleep 2
ask "Four bars, top to bottom: which colours? (expected red, green, blue, white)"
ph 'for c in /sys/class/vtconsole/vtcon*; do grep -q "frame buffer" $c/name && echo 1 >$c/bind; done; true'

log "5. blank, unblank, blank"
ph 'echo 4 >/sys/class/graphics/fb0/blank; sleep 3; echo "blank=$(cat /sys/class/graphics/fb0/blank)"' \
    2>&1 | tee -a "$OUT/notes.txt" || true
ask "Screen after blanking? (dark / still lit)"
# Unblank hung in v10: run it in the background and check whether it returns.
ph '(echo 0 >/sys/class/graphics/fb0/blank; echo "unblank returned at $(cut -d" " -f1 /proc/uptime)") &
    sleep 5; echo "blank=$(cat /sys/class/graphics/fb0/blank)"; echo "n9 after unblank" >/dev/tty1' \
    2>&1 | tee -a "$OUT/notes.txt" || true
dump 5-unblanked
summary 5-unblanked
ask "Screen after unblanking? (console text back / dark / other)"
ph 'echo 4 >/sys/class/graphics/fb0/blank; sleep 3' 2>&1 | tee -a "$OUT/notes.txt" || true
dump 5-blanked
ask "Screen after blanking again? (dark / still lit)"

if [ $KEEP = 0 ]; then
    log "powering off"
    ph 'poweroff -f' >/dev/null 2>&1 || true
fi
DONE=1
sleep 2
log "done: $OUT"
