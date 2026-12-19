#!/bin/sh
# What cpufreq, cpuidle and the OMAP3 power domains do, read only (Debian, kernel v33+). ~1 min.
# Usage: scripts/pm-survey.sh
# Snapshot, 20 s idle, snapshot, 15 s of CPU load with the clock and VDD1 sampled, 5 s after it.
# Changes no setting. Never write 1 to pm_debug/enable_off_mode on the way: CORE OFF on this HS
# chip is not safe on mainline yet (docs/HANDOFF.md, Next steps 0).
# USB is the link, so musb is active and CORE may well stay on: this is not a standby measurement.
# Results: build/hw/pm-<time>/survey.txt.
# shellcheck disable=SC2016  # single-quoted commands are meant to expand on the phone
set -eu
cd "$(dirname "$0")/.."
OUT=build/hw/pm-$(date +%Y%m%d-%H%M%S); mkdir -p "$OUT"
ssh -o UserKnownHostsFile=build/reference/known_hosts_debian -o HostKeyAlias=n9-debian \
    -o ConnectTimeout=5 root@192.168.2.15 sh -s >"$OUT/survey.txt" 2>&1 <<'PHONE' || echo "ssh exit $?"
C=/sys/devices/system/cpu/cpu0; D=/sys/kernel/debug
mountpoint -q $D || echo "no debugfs"
for r in /sys/class/regulator/*; do [ "$(cat $r/name 2>/dev/null)" = VDD1 ] && V=$r; done
now() { cut -d' ' -f1 /proc/uptime; }
freq() { echo "$(now) cpu $(cat $C/cpufreq/scaling_cur_freq) kHz, dpll1 $(cat $D/clk/dpll1_ck/clk_rate) Hz, VDD1 $(cat $V/microvolts) uV, abb $(cat $A/microvolts 2>/dev/null) uV"; }
for r in /sys/class/regulator/*; do [ "$(cat $r/name 2>/dev/null)" = abb_mpu_iva ] && A=$r; done
snap() {
    echo "--- snapshot $1 at $(now)"
    for s in $C/cpuidle/state*; do
        echo "$(cat $s/name) usage $(cat $s/usage) time_us $(cat $s/time) rejected $(cat $s/rejected) above $(cat $s/above) below $(cat $s/below) disable $(cat $s/disable)"
    done
    cat $D/pm_debug/count
    echo "battery $(cat /sys/class/power_supply/bq27*/uevent 2>/dev/null | grep -e CURRENT_NOW -e VOLTAGE_NOW -e STATUS | tr '\n' ' ')"
}
uname -a; uptime; lsmod | grep -e cpufreq -e thermal
echo "== cpufreq"
grep . $C/cpufreq/* 2>/dev/null
echo "== OPPs"; for o in $D/opp/cpu0/opp:*; do echo "${o##*/} available $(cat $o/available) turbo $(cat $o/turbo) $(cat $o/supply-*/u_volt_target 2>/dev/null | tr '\n' ' ')"; done
echo "== cpuidle $(cat /sys/devices/system/cpu/cpuidle/current_driver) $(cat /sys/devices/system/cpu/cpuidle/current_governor)"
echo "enable_off_mode $(cat $D/pm_debug/enable_off_mode)"
echo "== smartreflex"; grep . $D/smartreflex/*/autocomp
echo "== thermal"; grep . /sys/class/thermal/thermal_zone*/type /sys/class/thermal/thermal_zone*/temp
echo "== CM registers (functional clocks, idle status: what keeps CORE and PER on)"
for r in CORE_FCLKEN1:48004a00 CORE_FCLKEN3:48004a08 CORE_ICLKEN1:48004a10 CORE_IDLEST1:48004a20 \
         SGX_FCLKEN:48004b00 DSS_FCLKEN:48004e00 CAM_FCLKEN:48004f00 PER_FCLKEN:48005000 \
         PER_IDLEST:48005020 USBHOST_FCLKEN:48005400; do
    echo "${r%:*} $(busybox devmem 0x${r#*:} 32 2>&1 | tail -n 1)"
done
echo "== runtime PM: devices that are active"
for s in $(find /sys/devices/platform -path '*/power/runtime_status'); do
    [ "$(cat $s)" = active ] && echo "${s%/power/runtime_status}"; done | sed 's,/sys/devices/platform/,,' | tail -n 60
# The voltage controller's own VDD1 levels (PRM_VC_CMD_VAL_0: on, on-LP, retention, off; 12.5 mV steps
# from 600 mV) and the voltage processor's last one (PRM_VP1_VOLTAGE): "on" must match the OPP.
# The TWL's VDD1_VSEL (0xb9) is what kernels before v34 wrote; the TWL ignores it.
vc() { echo "VC CMD_VAL_0 $(busybox devmem 0x4830722c 32) VOLTCTRL $(busybox devmem 0x48307260 32) VP1_VOLTAGE $(busybox devmem 0x483072c0 32) TWL $(grep '^b9: ' $D/regmap/0-004b/registers)"; }
tis() { echo "time in state (10 ms): $(tr '\n' ' ' <$C/cpufreq/stats/time_in_state 2>/dev/null)"; }
echo "== idle"; vc; tis; snap before
# Builtins only between the sleeps: any command run here would raise the clock it reads.
l=; i=0; while [ $i -lt 20 ]; do sleep 1; read -r f <$C/cpufreq/scaling_cur_freq; l="$l $f"; i=$((i + 1)); done
snap after; echo "clock while idle:$l"; vc; tis
echo "== load"
timeout 15 sh -c 'while :; do :; done' &
for i in $(seq 14); do sleep 1; freq; done; wait
sleep 5; echo "== after load"; freq; snap end
dmesg | grep -i -e cpufreq -e 'opp' -e VDD1 -e smartreflex | grep -v -i -e gpio -e stopp -e support | tail -n 20
PHONE
cat "$OUT/survey.txt"; echo "in $OUT"
