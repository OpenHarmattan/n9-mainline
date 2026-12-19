#!/bin/sh
# CPU clock and voltage test (Debian, kernel v34+). ~80 s; give seconds for a longer mixed stage.
# Usage: scripts/pm-stress.sh [SECONDS]      (default 50)
# 1. Each OPP held for ~5 s (userspace governor): the voltage controller's VDD1 "on" level and the
#    voltage processor's last voltage must match the OPP; checksums run meanwhile.
# 2. ondemand, short bursts of checksums with idle gaps of 10-200 ms, so the clock and the idle state
#    keep changing. Every checksum is compared: a wrong one means the CPU or memory made an error.
# The cpufreq governor is put back to ondemand at the end. Nothing persistent is written.
# Results: build/hw/pmstress-<time>/.
# shellcheck disable=SC2016  # single-quoted commands are meant to expand on the phone
set -eu
cd "$(dirname "$0")/.."
OUT=build/hw/pmstress-$(date +%Y%m%d-%H%M%S); mkdir -p "$OUT"
{ echo "SECS=${1:-50}"; cat <<'PHONE'
C=/sys/devices/system/cpu/cpu0; F=/run/pm-stress.bin
trap 'echo ondemand >$C/cpufreq/scaling_governor; rm -f $F' EXIT
trap 'exit 1' INT TERM HUP
uname -rv; lsmod | grep -c omap3_isp; dmesg | wc -l
head -c 2000000 /dev/urandom >$F; REF=$(sha256sum <$F); N=0; BAD=0
hash() { N=$((N + 1)); [ "$(sha256sum <$F)" = "$REF" ] || { BAD=$((BAD + 1)); echo "WRONG checksum, run $N"; }; }
now() { read -r u _ </proc/uptime; u=${u%.*}; }
mv() { echo $((600000 + 12500 * $1)); }
echo "== held OPPs"
echo userspace >$C/cpufreq/scaling_governor
for f in 300000:1012500 600000:1200000 800000:1325000 300000:1012500 800000:1325000; do
    want=${f#*:}; f=${f%:*}; echo $f >$C/cpufreq/scaling_setspeed; sleep 0.2
    n0=$N; now; end=$((u + 5)); while [ $u -lt $end ]; do hash; now; done
    on=$(($(busybox devmem 0x4830722c 32) >> 24)); vp=$(($(busybox devmem 0x483072c0 32) & 255))
    r=ok; [ "$(mv $on)" = "$want" ] && [ "$(mv $vp)" = "$want" ] || r=MISMATCH
    echo "$f kHz (now $(cat $C/cpufreq/scaling_cur_freq)): OPP $want uV, controller on $(mv $on), processor $(mv $vp): $r; $((N - n0)) checksums"
done
echo ondemand >$C/cpufreq/scaling_governor
echo "== mixed, $SECS s"
st() { for s in $C/cpuidle/state*; do printf '%s %s/%sms  ' "$(cat $s/name)" "$(cat $s/usage)" "$(($(cat $s/time) / 1000))"; done; echo; tr '\n' ' ' <$C/cpufreq/stats/time_in_state; echo "transitions $(cat $C/cpufreq/stats/total_trans)"; }
st; now; end=$((u + SECS))
while [ $u -lt $end ]; do
    for g in 0.01 0.03 0.2 0.05; do hash; sleep $g; done
    hash; hash; hash; now
done
st
echo "checksums $N, wrong $BAD"
dmesg | grep -i -e TRANXDONE -e voltdm -e 'vdd_' -e smartreflex -e 'Failed to set' -e Oops -e 'I/O error' | tail -n 10
PHONE
} | ssh -o UserKnownHostsFile=build/reference/known_hosts_debian -o HostKeyAlias=n9-debian \
    -o ConnectTimeout=5 root@192.168.2.15 sh -s 2>&1 | tee "$OUT/stress.txt"
echo "in $OUT"
