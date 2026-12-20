#!/bin/sh
# Does the panel stay off after a blank, and if not, what turns it on again? (RESCUE image)
# Usage: scripts/panel-check.sh start [VALUE]   (blank value, default 1, as power-log.sh writes)
#        scripts/panel-check.sh fetch           (after about 35 s unplugged and a replug)
# Steps, each with the state of the panel's supply (vmmc2) after it: the blank, what power-log.sh
# does after it (LEDs, I2C autosuspend), 12 s idle, cable out, 30 s more.
# Kprobe events record every panel enable and disable and the caller of each step. Do not turn on
# the trace option "stacktrace": with return probes the ARM unwinder oopses (seen 2026-12-20).
# fb0/blank alone proves nothing: the DRM helper drops the result of the power-down.
# Run-time changes only; reads no DSS registers (those abort while the DSS is off).
# shellcheck disable=SC2016  # single-quoted text is meant to expand on the phone
set -eu
cd "$(dirname "$0")/.."
on_phone() {
    ssh -o UserKnownHostsFile=build/reference/known_hosts -o HostKeyAlias=n9-rescue \
        -o ConnectTimeout=5 root@192.168.2.15 "$@"
}
case ${1:-} in
start) V=${2:-1} ;;
fetch)
    OUT=build/hw/panel-$(date +%Y%m%d-%H%M%S); mkdir -p "$OUT"
    on_phone 'cat /tmp/panel.log; echo "== trace"; cat /sys/kernel/tracing/trace; echo "== dmesg"; dmesg' >"$OUT/log.txt"
    sed '/^== dmesg/,$d' "$OUT/log.txt"
    echo "in $OUT"; exit ;;
*) sed -n '2,11p' "$0"; exit 2 ;;
esac
case $V in [0-4]) ;; *) echo "VALUE must be 0-4" >&2; exit 2 ;; esac
{ echo "V=$V"; cat <<'PHONE'; } | on_phone 'cat >/tmp/panel.sh; rm -f /tmp/panel.log; setsid sh /tmp/panel.sh </dev/null >/tmp/panel.log 2>&1 &'
T=/sys/kernel/tracing
now() { cut -d' ' -f1 /proc/uptime; }
plugged() { [ "$(cat /sys/class/udc/*/state)" = configured ]; }
for r in /sys/class/regulator/*; do [ "$(cat "$r/name")" = vmmc2 ] && R=$r; done
st() { echo "$(now) $1: vmmc2 users $(cat "$R/num_users") $(cat "$R/state"), fb0 blank $(cat /sys/class/graphics/fb0/blank)"; }
watch() { i=0; while [ $i -lt "$2" ]; do sleep 1; i=$((i + 1)); st "$1"; done; }
[ -e $T/kprobe_events ] || mount -t tracefs tracefs $T
echo 0 >$T/tracing_on; echo 0 >$T/events/enable; echo >$T/kprobe_events; echo >$T/trace
for f in dsicm_enable dsicm_disable dsicm_unprepare drm_fb_helper_pan_display drm_fb_helper_set_par drm_client_modeset_commit do_blank_screen do_unblank_screen fbcon_switch; do
    echo "p:n9/$f $f from=%lr:symbol" >>$T/kprobe_events || echo "ERR no probe on $f"
done
echo 'p:n9/fb_blank fb_blank blank=%r1:s32 from=%lr:symbol' >>$T/kprobe_events
for f in drm_client_modeset_dpms drm_client_modeset_commit_locked dsicm_disable; do
    echo "r:n9/${f}_ret $f ret=\$retval:s32" >>$T/kprobe_events || echo "ERR no return probe on $f"
done
echo uptime >$T/trace_clock; echo 0 >$T/options/stacktrace
echo 1 >$T/events/n9/enable; echo 1 >$T/tracing_on
uname -rv; st "before"
echo "$V" >/sys/class/graphics/fb0/blank; st "blank=$V written"; watch blanked 5
for l in /sys/class/leds/*; do echo none >$l/trigger; echo 0 >$l/brightness; done 2>/dev/null; st "LEDs off"
for p in /sys/bus/platform/devices/480[67]*.i2c/power/autosuspend_delay_ms; do echo 0 >"$p"; done; st "i2c autosuspend 0"
watch idle 12
st "waiting for the unplug"
while plugged; do sleep 1; done
st "cable out"; watch unplugged 30
echo "DONE at $(now): plug the cable in"
PHONE
sleep 8; on_phone 'cat /tmp/panel.log'
echo "armed. Wait 15 s, unplug the cable, look at the screen, plug back in after 40 s, then: scripts/panel-check.sh fetch"
