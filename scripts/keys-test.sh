#!/bin/sh
# Power and volume key test on Debian (kernel v32+, twl4030_keypad and twl4030_pwrbutton).
# Usage: scripts/keys-test.sh start       info, idle IRQ check, then log both keys in the background
#        scripts/keys-test.sh stop DIR    stop the log, fetch it, print the summary
#        scripts/keys-test.sh summary DIR (off the phone: redo summary.txt)
# Between start and stop the owner presses the keys. The power key does not shut Debian down
# meanwhile: a logind inhibitor is held by the logging unit, n9-keylog, and ends with it (stop, or
# after 15 min). RAM only: the log is in /run on the phone. Results: build/hw/keys-<time>/.
# shellcheck disable=SC2016  # single-quoted commands are meant to expand on the phone
set -eu
cd "$(dirname "$0")/.."
ph() {
    ssh -o UserKnownHostsFile=build/reference/known_hosts_debian -o HostKeyAlias=n9-debian \
        -o ConnectTimeout=5 root@192.168.2.15 "$@"
}
irq() { echo "$1"; ph 'grep -i -e keypad -e pwrbutton -e twl /proc/interrupts' || true; }

# One line per press: key, time, how long it was held, autorepeats.
summary() {
    python3 -I - "$1" <<'EOF'
import re, sys, os
EV = re.compile(r"time ([0-9.]+), type 1 \(EV_KEY\), code \d+ \((\w+)\), value (\d)")
ev = []
for n in ("keypad", "power"):
    with open(os.path.join(sys.argv[1], n + ".log"), errors="replace") as f:
        ev += [(float(m[1]), m[2], int(m[3])) for m in map(EV.search, f) if m]
ev.sort()
down, t0 = {}, ev[0][0] if ev else 0
if not ev:
    print("no key events")
for t, k, v in ev:
    if v == 1:
        others = [o for o in down if o != k]
        if k in down:
            print(f"{t-t0:8.2f} {k}: second press without a release")
        down[k] = [t, 0]
        if others:
            print(f"{t-t0:8.2f} {k} pressed while {', '.join(others)} held")
    elif k not in down:
        print(f"{t-t0:8.2f} {k}: value {v} without a press")
    elif v == 2:
        down[k][1] += 1
    else:
        s, r = down.pop(k)
        print(f"{s-t0:8.2f} {k} held {t-s:.2f} s, {r} repeats")
for k in down:
    print(f"STUCK: {k} never released")
EOF
}

case "${1:-}" in
start)
    OUT=build/hw/keys-$(date +%Y%m%d-%H%M%S); mkdir -p "$OUT"
    ph 'uname -a; cat /proc/cmdline; uptime; cat /proc/bus/input/devices
        lsmod | grep -i twl4030; dmesg | grep -i -e keypad -e pwrbutton -e "input:"
        systemctl --failed --no-legend' | tee "$OUT/info.txt"
    { irq before-idle; sleep 10; irq after-10s-idle; } | tee "$OUT/irq.txt"
    ph 'set -e
        k= p=
        for e in /sys/class/input/event*; do
            case "$(cat $e/device/name)" in
            *[Kk]eypad*) k=/dev/input/${e##*/} ;;
            *pwrbutton*) p=/dev/input/${e##*/} ;;
            esac
        done
        echo "keypad $k power $p"; [ -n "$k" ] && [ -n "$p" ]
        mkdir -p /run/n9-keys
        systemd-run --quiet --collect --unit=n9-keylog -p RuntimeMaxSec=900 \
            systemd-inhibit --what=handle-power-key --why=keys-test --mode=block sh -c \
            "stdbuf -oL evtest $k >/run/n9-keys/keypad.log 2>&1 </dev/null &
             stdbuf -oL evtest $p >/run/n9-keys/power.log 2>&1 </dev/null & wait"
        sleep 2; systemctl is-active n9-keylog; systemd-inhibit --list --no-pager | grep keys-test
        head -20 /run/n9-keys/*.log'
    echo "logging; after the presses: scripts/keys-test.sh stop $OUT" ;;
stop)
    OUT=$2
    ph 'systemctl stop n9-keylog' || true
    ph 'tar -C /run/n9-keys -cf - .' | tar -C "$OUT" -xf -
    irq after-presses | tee -a "$OUT/irq.txt"
    ph dmesg >"$OUT/dmesg-end.txt"
    summary "$OUT" | tee "$OUT/summary.txt" ;;
summary) summary "$2" | tee "$2/summary.txt" ;;
*) sed -n '2,5p' "$0"; exit 1 ;;
esac
