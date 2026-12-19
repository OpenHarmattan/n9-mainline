#!/bin/sh
# Magnetometer test on Debian (kernel v33+, ak8975 at 2-000f, IIO).
# Usage: scripts/mag-test.sh start       info, supplies, 10 s at rest, cold reads, then log in the background
#        scripts/mag-test.sh stop DIR    stop the log, fetch it, print the summary
#        scripts/mag-test.sh summary DIR (off the phone: redo summary.txt)
# Between start and stop the owner holds the phone in six positions, ~6 s each, in this order
# (portrait, seen from the front; away from magnets, speakers and steel):
#   1 flat, screen up     2 flat, screen down   3 upright, top up
#   4 upright, top down   5 right edge up       6 left edge up
# then turns it slowly through all directions for ~20 s.
# No compass needed: in Central Europe the field points steeply down (~65 deg, ~45 of ~50 uT),
# so the axis that points up must read clearly negative. RAM only: the log is in /run on the phone.
# Results: build/hw/mag-<time>/.
# shellcheck disable=SC2016  # single-quoted commands are meant to expand on the phone
set -eu
cd "$(dirname "$0")/.."
ph() {
    ssh -o UserKnownHostsFile=build/reference/known_hosts_debian -o HostKeyAlias=n9-debian \
        -o ConnectTimeout=5 root@192.168.2.15 "$@"
}

# Raw counts in, uT in the phone's frame out (scale and mount matrix from info.txt).
summary() {
    python3 -I - "$1" <<'EOF'
import os, re, statistics as st, sys
d = sys.argv[1]
info = open(os.path.join(d, "info.txt")).read()
scale = [float(re.search(rf"^scale_{a} (\S+)$", info, re.M)[1]) * 100 for a in "xyz"]  # G -> uT
mm = re.search(r"^mount_matrix (.+)$", info, re.M)[1]
M = [[float(v) for v in r.split(",")] for r in mm.split(";")]
print("uT per count", [round(s, 4) for s in scale], " mount matrix", mm)

def load(name):
    out, bad = [], 0
    with open(os.path.join(d, name)) as f:
        for l in f:
            try:
                t, *r = map(float, l.split())
                c = [a * b for a, b in zip(r, scale, strict=True)]
            except ValueError:
                bad += 1
                continue
            out.append((t, [sum(m * v for m, v in zip(row, c)) for row in M]))
    return out, bad

def norm(v):
    return sum(x * x for x in v) ** .5
def fmt(v):
    return "  ".join(f"{a} {x:7.1f}" for a, x in zip("xyz", v)) + f"  |B| {norm(v):6.1f}"
def mean(s):
    return [st.fmean(c) for c in zip(*(v for _, v in s))]
def spread(s):
    return [st.pstdev(c) for c in zip(*(v for _, v in s))]

r, bad = load("rest.txt")
if len(r) > 2:
    dt = (r[-1][0] - r[0][0]) / (len(r) - 1)
    print(f"at rest: {len(r)} samples, {bad} bad, {1 / dt:.1f}/s")
    print("  mean", fmt(mean(r)))
    print("  std ", "  ".join(f"{a} {x:.2f}" for a, x in zip("xyz", spread(r))))
if not os.path.exists(os.path.join(d, "log.txt")):
    sys.exit()
s, bad = load("log.txt")
print(f"log: {len(s)} samples, {bad} bad")
if not s:
    sys.exit("no samples")
# Least-squares sphere: |v|^2 = 2 v.o + k. Offset = the phone's own magnetism (hard iron).
A = [[0.0] * 5 for _ in range(4)]
for _, v in s:
    row = [2 * x for x in v] + [1.0, sum(x * x for x in v)]
    for i in range(4):
        for j in range(5):
            A[i][j] += row[i] * row[j]
try:
    for i in range(4):
        p = max(range(i, 4), key=lambda k: abs(A[k][i]))
        A[i], A[p] = A[p], A[i]
        for k in range(4):
            if k != i:
                f = A[k][i] / A[i][i]
                A[k] = [a - f * b for a, b in zip(A[k], A[i])]
    o = [A[i][4] / A[i][i] for i in range(3)]
    R = (A[3][4] / A[3][3] + sum(x * x for x in o)) ** .5
    res = st.pstdev(norm([a - b for a, b in zip(v, o)]) for _, v in s)
    print(f"sphere fit: field {R:.1f} uT, residual {res:.1f} uT, offset", fmt(o))
except (ZeroDivisionError, TypeError):
    o = [0.0] * 3
    print("sphere fit failed (not enough different directions); offset 0")
# Still stretches: >= 2.5 s in which every axis stays within 4 uT of the stretch's start.
print("held positions (offset removed), in order:")
i = n = 0
while i < len(s):
    j = i
    while j < len(s) and max(abs(a - b) for a, b in zip(s[j][1], s[i][1])) < 4:
        j += 1
    if s[j - 1][0] - s[i][0] >= 2.5:
        n += 1
        v = [a - b for a, b in zip(mean(s[i:j]), o)]
        k = max(range(3), key=lambda q: abs(v[q]))
        up = ("-" if v[k] > 0 else "+") + "xyz"[k]
        print(f" {n:2} t={s[i][0]-s[0][0]:6.1f} +{s[j-1][0]-s[i][0]:4.1f}s  {fmt(v)}  up = {up}")
        i = j
    else:
        i += 1
print("expected: +z, -z, +y, -y, +x, -x")
EOF
}

# On the phone: one line per sample: uptime, raw x y z. $1 = seconds.
SAMPLER='cd /sys/bus/i2c/devices/2-000f/iio:device* || exit 1
read -r now _ </proc/uptime; end=$((${now%.*} + SECS))
while [ "${now%.*}" -lt "$end" ]; do
    x=ERR y=ERR z=ERR
    read -r x <in_magn_x_raw; read -r y <in_magn_y_raw; read -r z <in_magn_z_raw
    read -r now _ </proc/uptime
    echo "$now ${x:-ERR} ${y:-ERR} ${z:-ERR}"
done'

case "${1:-}" in
start)
    OUT=build/hw/mag-$(date +%Y%m%d-%H%M%S); mkdir -p "$OUT"
    ph 'uname -a; uptime; systemctl --failed --no-legend
        dmesg | grep -e ak8975 -e 2-000f | grep -v -i gpio
        cd /sys/bus/i2c/devices/2-000f/iio:device* || exit 1
        pwd; ls; echo "name $(cat name)"
        for a in x y z; do echo "scale_$a $(cat in_magn_${a}_scale)"; done
        for m in in_mount_matrix mount_matrix in_magn_mount_matrix; do
            [ -e $m ] && echo "mount_matrix $(cat $m)"; done
        ls -l /sys/bus/i2c/devices/2-000f/ | grep supplier
        for r in /sys/class/regulator/*; do
            case "$(cat $r/name 2>/dev/null)" in
            vaux1|vio) echo "$(cat $r/name): $(cat $r/state) $(cat $r/microvolts) uV, $(cat $r/num_users) users" ;;
            esac
        done' | tee "$OUT/info.txt"
    ph "SECS=10; $SAMPLER" >"$OUT/rest.txt"
    # Single reads after the 50 ms autosuspend: each starts from a runtime-suspended chip.
    ph 'cd /sys/bus/i2c/devices/2-000f/iio:device*
        for i in 1 2 3 4 5 6 7 8 9 10; do
            sleep 0.5; s=$(cat ../power/runtime_status); echo "$s $(cat in_magn_x_raw)"; done' 2>&1 |
        tee "$OUT/cold.txt"
    summary "$OUT"
    printf '%s\n' "SECS=600; $SAMPLER" | ph 'mkdir -p /run/n9-mag; cat >/run/n9-mag/sample.sh
        systemd-run --quiet --collect --unit=n9-maglog \
            sh -c "exec sh /run/n9-mag/sample.sh >/run/n9-mag/log.txt 2>/run/n9-mag/err.txt"
        sleep 1; systemctl is-active n9-maglog; tail -n 2 /run/n9-mag/log.txt'
    echo "logging (10 min at most); after the positions: scripts/mag-test.sh stop $OUT" ;;
stop)
    OUT=$2
    ph 'systemctl stop n9-maglog' || true
    ph 'tar -C /run/n9-mag -cf - .' | tar -C "$OUT" -xf -
    ph dmesg >"$OUT/dmesg-end.txt"
    grep -e 'ak8975 2-000f: .*[Ee]rror' "$OUT/dmesg-end.txt" | tail -n 5 || true
    summary "$OUT" | tee "$OUT/summary.txt" ;;
summary) summary "$2" | tee "$2/summary.txt" ;;
*) sed -n '2,5p' "$0"; exit 1 ;;
esac
