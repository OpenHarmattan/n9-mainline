#!/bin/sh
# Do CORE and PER go to retention with the cable out? (v35+, RESCUE image: the root is in RAM, so
# neither the missing NFS server nor a memory error can do harm.)
# Usage: scripts/core-ret.sh start [SECONDS]   (default 25 per phase; then unplug the cable)
#        scripts/core-ret.sh fetch             (after the last phase and a replug)
# The phone waits for the unplug, settles 8 s, then: phase idle, and phase sums (a checksum of a
# 4 MB RAM file every 2 s: CORE sleeps in the pauses, a wrong sum means SDRAM or CPU errors).
# Changes at run time only: the display blanked, I2C autosuspend 0 (1 s by default).
# Never writes pm_debug/enable_off_mode. Results: build/hw/coreret-<time>/log.txt.
# shellcheck disable=SC2016  # single-quoted text is meant to expand on the phone
set -eu
cd "$(dirname "$0")/.."
on_phone() {
    ssh -o UserKnownHostsFile=build/reference/known_hosts -o HostKeyAlias=n9-rescue \
        -o ConnectTimeout=5 root@192.168.2.15 "$@"
}
case ${1:-} in
start) S=${2:-25} ;;
fetch)
    OUT=build/hw/coreret-$(date +%Y%m%d-%H%M%S); mkdir -p "$OUT"
    on_phone 'cat /tmp/core-ret.log; echo "== dmesg"; dmesg' >"$OUT/log.txt"
    sed '/^== dmesg/,$d' "$OUT/log.txt"
    grep -i -e 'Oops' -e 'eocz' -e 'mismatch' -e 'DPLL3' -e 'WARNING' -e 'omap_wdt' "$OUT/log.txt" || true
    echo "in $OUT"; exit ;;
*) sed -n '2,10p' "$0"; exit 2 ;;
esac
case $S in ''|*[!0-9]*) echo "SECONDS must be a number" >&2; exit 2 ;; esac
{ echo "SECS=$S"; cat <<'PHONE'; } | on_phone 'cat >/tmp/core-ret.sh; rm -f /tmp/core-ret.log; setsid sh /tmp/core-ret.sh </dev/null >/tmp/core-ret.log 2>&1 &'
C=/sys/devices/system/cpu/cpu0; D=/sys/kernel/debug
now() { cut -d' ' -f1 /proc/uptime; }
plugged() { [ "$(cat /sys/class/udc/*/state)" = configured ]; }
reg() { echo "$1 $(busybox devmem "$2" 32 2>&1 | tail -n 1)"; }
snap() {
    echo "--- $1 at $(now)"
    for s in $C/cpuidle/state*; do echo "$(cat $s/name) usage $(cat $s/usage) time_us $(cat $s/time)"; done
    cat $D/pm_debug/count; echo "times (ns)"; grep -e core -e per_ -e mpu $D/pm_debug/time
    reg CORE_FCLKEN1 0x48004a00; reg CORE_FCLKEN3 0x48004a08; reg CORE_ICLKEN1 0x48004a10
    reg CORE_IDLEST1 0x48004a20; reg WKUP_FCLKEN 0x48004c00; reg PER_FCLKEN 0x48005000
    reg DSS_FCLKEN 0x48004e00; reg USBHOST_FCLKEN 0x48005400
    reg AUTOIDLE_PLL 0x48004d30; reg IDLEST_CKGEN 0x48004d20
    reg CLKSTCTRL_EMU 0x48005148; reg PWSTST_EMU 0x483071e4
    reg CORE_PWSTCTRL 0x48306ae0; reg CORE_PREPWSTST 0x48306ae8; reg PER_PREPWSTST 0x483070e8
    reg WD_SYSCONFIG 0x48314010
    echo "battery $(grep -e CURRENT_NOW -e VOLTAGE_NOW -e STATUS /sys/class/power_supply/bq27*/uevent | tr '\n' ' ')"
    echo "active: $(for s in $(find /sys/devices/platform -path '*/power/runtime_status'); do
        [ "$(cat "$s")" = active ] && echo "${s%/power/runtime_status}"; done | sed 's,.*/,,' | tr '\n' ' ')"
}
phase() {    # name, command run every 2 s
    snap "$1 before"; i=0
    while [ $i -lt $SECS ]; do
        sleep 2; i=$((i + 2)); $2
        plugged && { echo "cable back in phase $1, stop"; snap "$1 cut"; exit; }
    done
    snap "$1 after"
}
hash() { N=$((N + 1)); [ "$(sha256sum <$F)" = "$REF" ] || { BAD=$((BAD + 1)); echo "WRONG checksum, run $N at $(now)"; }; }
uname -rv
# DRM's first connector poll, ~14.5 s after boot, lights the panel again without changing fb0/blank.
while read -r t _ </proc/uptime; [ "${t%.*}" -lt 20 ]; do sleep 1; done
echo 1 >/sys/class/graphics/fb0/blank
for p in /sys/bus/platform/devices/480[67]*.i2c/power/autosuspend_delay_ms; do echo 0 >"$p"; done
F=/tmp/sum.bin; head -c 4000000 /dev/urandom >$F; REF=$(sha256sum <$F); N=0; BAD=0
snap plugged
while plugged; do sleep 1; done
echo "cable out at $(now)"; sleep 8
plugged && { echo "cable back too early"; exit; }
phase idle :
phase sums hash
echo "checksums $N, wrong $BAD"; echo "DONE at $(now): plug the cable in"
PHONE
echo "armed. Unplug the cable; plug it back in after about $((2 * S + 20)) s, then: scripts/core-ret.sh fetch"
