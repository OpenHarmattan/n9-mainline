#!/bin/sh
# Read-only battery/charger probe on the N9 under Debian (battery plan, Tasks 1-2).
# Runs on the host; every command on the phone only reads. Usage: scripts/battery-probe.sh [logdir]
# Bus numbers are mainline's: i2c-0 = OMAP I2C1 (TWL), i2c-1 = I2C2 (gauge 0x55, charger 0x6b),
# i2c-2 = I2C3. Harmattan counts from 1.
set -u
cd "$(dirname "$0")/.."
LOG=${1:-build/hw/charging-probe-$(date +%Y%m%d-%H%M)}
mkdir -p "$LOG"
SSH="ssh -o UserKnownHostsFile=build/reference/known_hosts_debian -o HostKeyAlias=n9-debian root@192.168.2.15"
$SSH 'command -v i2cget >/dev/null || DEBIAN_FRONTEND=noninteractive apt-get -qq install -y i2c-tools >/dev/null' 
$SSH sh -s <<'P' | tee "$LOG/probe.log"
echo "== $(date -Is) $(uname -r) up $(cut -d' ' -f1 /proc/uptime)s"
echo "== i2cdetect bus 1 (0x50-0x6f)"; i2cdetect -y -r 1 0x50 0x6f
echo "== gauge 0x55 (raw words)"
for r in 0x08 0x0a 0x0c 0x0e; do printf '%s %s\n' $r "$(i2cget -f -y 1 0x55 $r w)"; done
echo "== bq24153 0x6b regs 0-6"
for r in 0 1 2 3 4 5 6; do printf '%s %s\n' $r "$(i2cget -f -y 1 0x6b $r)"; done
echo "== TWL BCC 0x4a 0xaa-0xae"
for r in 0xaa 0xab 0xac 0xad 0xae; do printf '%s %s\n' $r "$(i2cget -f -y 0 0x4a $r)"; done
echo "== power_supply"
for d in /sys/class/power_supply/*; do echo "-- $d"; for f in "$d"/*; do [ -f "$f" ] && [ -r "$f" ] && printf '%s=%s\n' "${f##*/}" "$(cat "$f" 2>&1)"; done; done
echo "== dmesg"; dmesg | grep -i -E "bq27|batter|power_supply|i2c" | tail -30
P
echo "log: $LOG/probe.log"
