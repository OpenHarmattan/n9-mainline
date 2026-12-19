#!/bin/sh
# One short touchscreen session on Debian (kernel v28+, atmel_mxt_ts on i2c 1-004b).
# Usage: scripts/touch-test.sh [--keep]
#        scripts/touch-test.sh --marker W H STRIDE BPP CORNER >file.raw   (off the phone: one marker frame)
#        scripts/touch-test.sh --summary DIR                              (off the phone: redo summary.txt)
#   Boot the Debian image first (build/reference/wait-nolo.sh build/zImage-n9-v29) and wait for SSH.
#   --keep: leave the phone running at the end (default: blank fb0, then systemctl poweroff).
#
# The chip runs its own factory (NVM) settings. Nothing is written to it: the script refuses to
# run if a maxtouch.cfg exists (the driver would save it to the chip's NVM), and never touches the
# driver's update_fw / update_cfg.
#
# What it does, in this order:
#   1. checks, then installs build/modules into the live root and makes sure the loaded
#      atmel_mxt_ts is the one just built;
#   2. saves the driver's boot messages, the chip's configuration objects (read only), the input
#      device's ranges (evtest), the GPIO 61 pad mux (debugfs pinctrl), the chip's firmware and
#      hardware version, and the IRQ count before and after 10 s idle;
#   3. for each corner of the native 480x854 frame and the centre: draws a white 40x40 square on
#      fb0 (fbcon unbound); the owner taps it 3 times while evtest logs, IRQ count before/after;
#   4. two swipes along the long axis;
#   5. IRQ count again, rebind fbcon, blank, poweroff;
#   6. summary.txt: first position of each touch-down vs the square's centre.
# Everything lands in build/hw/touch-<time>/.
# shellcheck disable=SC2016  # single-quoted commands are meant to expand on the phone
set -eu
cd "$(dirname "$0")/.."

# Marker frames and the summary, in python (also usable off the phone, see Usage).
py() {
    python3 -I - "$@" <<'EOF'
import os, re, sys

def centre(name, w, h):
    m = 40
    return {"top-left": (m, m), "top-right": (w - 1 - m, m),
            "bottom-left": (m, h - 1 - m), "bottom-right": (w - 1 - m, h - 1 - m),
            "centre": (w // 2, h // 2)}[name]

def marker(w, h, stride, bpp, name):
    assert bpp == 32, f"unexpected bpp {bpp}"
    cx, cy = centre(name, w, h)
    out = bytearray(stride * h)
    white = b"\xff\xff\xff\x00" * 40          # XRGB8888, little endian
    for y in range(cy - 20, cy + 20):
        off = y * stride + (cx - 20) * 4
        out[off:off + len(white)] = white
    sys.stdout.buffer.write(out)

EV = re.compile(r"^Event: time [0-9.]+, type 3 \(EV_ABS\), code \d+ \((ABS_MT_POSITION_[XY]|ABS_MT_TRACKING_ID|ABS_[XY])\), value (-?\d+)")
def events(path):
    if not os.path.exists(path):
        return []
    with open(path, errors="replace") as f:
        return [(m.group(1), int(m.group(2))) for m in map(EV.match, f) if m]

def ranges(path):
    r, code = {}, None
    if os.path.exists(path):
        for line in open(path, errors="replace"):
            m = re.match(r"\s+Event code \d+ \((ABS_MT_POSITION_[XY])\)", line)
            if m:
                code = m.group(1)
                continue
            m = re.match(r"\s+Max\s+(-?\d+)", line)
            if m and code:
                r[code] = int(m.group(1))
                code = None
    return r

def summary(d):
    w, h = map(int, open(os.path.join(d, "geom.txt")).read().split()[:2])
    rng = ranges(os.path.join(d, "evtest-info.txt"))
    mx, my = rng.get("ABS_MT_POSITION_X"), rng.get("ABS_MT_POSITION_Y")
    print(f"panel {w}x{h}; reported range X 0..{mx} Y 0..{my}")
    for name in ("top-left", "top-right", "bottom-left", "bottom-right", "centre"):
        ev = events(os.path.join(d, f"corner-{name}.log"))
        cx, cy = centre(name, w, h)
        # Each touch-down (tracking id >= 0) is followed by its first X and Y.
        downs, cur = [], None
        for c, v in ev:
            if c == "ABS_MT_TRACKING_ID":
                cur = [None, None] if v >= 0 else None
                if cur is not None:
                    downs.append(cur)
            elif cur is not None and c in ("ABS_MT_POSITION_X", "ABS_MT_POSITION_Y"):
                i = c[-1] == "Y"
                if cur[i] is None:
                    cur[i] = v
        if not downs:
            print(f"{name:13s} marker ({cx},{cy}) touch: none logged")
            continue
        for x, y in downs:
            if x is None or y is None:
                print(f"{name:13s} marker ({cx},{cy}) touch ({x},{y}) incomplete")
            else:
                print(f"{name:13s} marker ({cx},{cy}) touch ({x},{y}) difference ({x - cx},{y - cy})")
    for name in ("swipe-1", "swipe-2"):
        ev = events(os.path.join(d, f"{name}.log"))
        for axis in ("ABS_MT_POSITION_X", "ABS_MT_POSITION_Y"):
            v = [val for c, val in ev if c == axis]
            print(f"{name} {axis}: {len(v)} events" + (f", first {v[0]} last {v[-1]}" if v else ""))

cmd = sys.argv[1]
if cmd == "marker":
    marker(*map(int, sys.argv[2:6]), sys.argv[6])
elif cmd == "summary":
    summary(sys.argv[2])
EOF
}

case "${1:-}" in
--marker) shift; py marker "$@"; exit ;;
--summary) py summary "$2" | tee "$2/summary.txt"; exit ;;
esac

KEEP=0; [ "${1:-}" = --keep ] && KEEP=1
SSH="ssh -o UserKnownHostsFile=build/reference/known_hosts_debian -o HostKeyAlias=n9-debian -o ConnectTimeout=5 root@192.168.2.15"
ph() { $SSH "$@"; }

for f in /srv/n9-rootfs/lib/firmware/maxtouch.cfg /srv/n9-rootfs/usr/lib/firmware/maxtouch.cfg; do
    [ -e "$f" ] && { echo "$f exists: the driver would write it to the chip's NVM. Remove it first." >&2; exit 1; }
done
$SSH true || { echo "no SSH to Debian on the phone (boot build/zImage-n9-v29 first)" >&2; exit 1; }
REL=$(ls build/modules/lib/modules)
[ "$(ph uname -r)" = "$REL" ] || { echo "phone runs $(ph uname -r), build/modules is $REL" >&2; exit 1; }
ph 'ls /lib/firmware/maxtouch.cfg /usr/lib/firmware/maxtouch.cfg 2>/dev/null' | grep -q . &&
    { echo "maxtouch.cfg on the phone: remove it first" >&2; exit 1; }

OUT=build/hw/touch-$(date +%Y%m%d-%H%M%S)
mkdir -p "$OUT"
log() { echo "$(date +%T) $*" | tee -a "$OUT/notes.txt"; }
ask() { printf '%s\n> ' "$1"; read -r a; echo "$(date +%T) Q: $1 A: $a" >>"$OUT/notes.txt"; }

DONE=0
# On any failure: rebind fbcon, blank fb0 and power off (burn-in), unless --keep.
cleanup() {
    if [ $DONE = 0 ] && [ $KEEP = 0 ]; then
        echo "aborted: blanking and powering off" >&2
        ph 'for c in /sys/class/vtconsole/vtcon*; do grep -q "frame buffer" $c/name && echo 1 >$c/bind; done
            echo 4 >/sys/class/graphics/fb0/blank; sleep 1; systemctl poweroff' >/dev/null 2>&1 || true
    fi
}
trap cleanup EXIT INT TERM

log "1. modules ($REL) into the live root"
ph 'uname -a; cat /proc/cmdline' >"$OUT/uname.txt"
tar -C build/modules/lib/modules -cf - . | ph 'tar --no-same-owner -C /usr/lib/modules -xf -'
WANT=$(modinfo -F srcversion "$(find build/modules -name 'atmel_mxt_ts.ko*' | head -1)")
HAVE=$(ph 'cat /sys/module/atmel_mxt_ts/srcversion 2>/dev/null || true')
if [ "$HAVE" != "$WANT" ]; then
    log "loaded atmel_mxt_ts srcversion '$HAVE', built '$WANT': reloading"
    ph 'modprobe -r atmel_mxt_ts 2>/dev/null; modprobe atmel_mxt_ts; sleep 3'
fi
log "atmel_mxt_ts srcversion $(ph cat /sys/module/atmel_mxt_ts/srcversion) (built $WANT)"

log "2. driver, ranges, pad, IRQ"
ph 'dmesg | grep -i -e mxt -e maxtouch -e 1-004b; echo "driver: $(readlink /sys/bus/i2c/devices/1-004b/driver)"
    cd /sys/bus/i2c/devices/1-004b && echo "fw_version $(cat fw_version 2>/dev/null) hw_version $(cat hw_version 2>/dev/null)"' \
    2>&1 | tee "$OUT/dmesg.txt"
# The chip's configuration objects, read only (the driver's "object" attribute).
ph 'cat /sys/bus/i2c/devices/1-004b/object' >"$OUT/object.txt" 2>&1 || true
EV=$(ph 'for e in /sys/class/input/event*; do
             [ "$(cat $e/device/name)" = "Atmel maXTouch Touchscreen" ] && echo /dev/input/${e##*/}; done; true')
[ -n "$EV" ] || { log "no 'Atmel maXTouch Touchscreen' input device"; exit 1; }
log "input device $EV"
ph "timeout 1 stdbuf -oL evtest $EV </dev/null" >"$OUT/evtest-info.txt" 2>&1 || true
grep -A5 'ABS_MT_POSITION_[XY]' "$OUT/evtest-info.txt" | tee -a "$OUT/notes.txt" || true
ph 'mountpoint -q /sys/kernel/debug || mount -t debugfs none /sys/kernel/debug
    grep -H 480020c8 /sys/kernel/debug/pinctrl/*/pins' >"$OUT/pins.txt" 2>&1 || true
log "GPIO 61 pad (0x480020c8; mode 4 input = 0x0104 or 0x011c with pull-up): $(cat "$OUT/pins.txt")"
irq() { echo "$1 $(ph 'grep -i -e maxtouch -e mxt /proc/interrupts' || echo none)" | tee -a "$OUT/irq.txt"; }
irq before-idle
sleep 10
irq after-10s-idle

log "3. corner taps"
ph 'for c in /sys/class/vtconsole/vtcon*; do grep -q "frame buffer" $c/name && echo 0 >$c/bind; done
    echo 0 >/sys/class/graphics/fb0/blank; true'
GEOM=$(ph 'cd /sys/class/graphics/fb0 && echo $(cat virtual_size | tr , " ") $(cat stride) $(cat bits_per_pixel)')
echo "$GEOM" >"$OUT/geom.txt"
log "fb0 geometry: $GEOM (width height stride bpp)"
# One evtest run, logged; the owner touches while it runs.
# The IRQ count around it tells "chip never interrupted" from "interrupted, nothing reported".
irqn() { ph 'grep -i -e maxtouch -e mxt /proc/interrupts' | awk '{print $2}'; }
capture() {
    i0=$(irqn)
    ph "timeout $2 stdbuf -oL evtest $EV </dev/null" >"$OUT/$1.log" 2>&1 || true
    i1=$(irqn)
    log "$1: $(grep -c '^Event: time' "$OUT/$1.log" || true) events," \
        "$(grep -c 'ABS_MT_TRACKING_ID), value [0-9]' "$OUT/$1.log" || true) touch-downs, IRQs $i0 -> $i1"
}
for c in top-left top-right bottom-left bottom-right centre; do
    # shellcheck disable=SC2086
    py marker $GEOM "$c" | ph 'cat >/dev/fb0'
    ask "A white square is on the screen. Which physical corner is it in (phone held how)? Press Enter, then within 10 s tap it 3 times, a short pause between taps."
    capture "corner-$c" 10
done

log "4. swipes"
ph 'dd if=/dev/zero of=/dev/fb0 bs=64k 2>/dev/null; true'
ask "Swipe 1: press Enter, then within 8 s swipe slowly along the LONG side of the screen, end to end."
capture swipe-1 8
ask "Swipe 2: press Enter, then within 8 s swipe back the other way."
capture swipe-2 8

log "5. IRQ, blank, power off"
irq after-taps
ph 'for c in /sys/class/vtconsole/vtcon*; do grep -q "frame buffer" $c/name && echo 1 >$c/bind; done
    echo 4 >/sys/class/graphics/fb0/blank; true'
ph dmesg >"$OUT/dmesg-end.txt" 2>&1 || true
py summary "$OUT" | tee "$OUT/summary.txt"
if [ $KEEP = 0 ]; then
    log "powering off"
    ph 'systemctl poweroff' >/dev/null 2>&1 || true
fi
DONE=1
log "done: $OUT"
