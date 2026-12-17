#!/bin/sh
# bq24153 charging check on the N9 under Debian (battery plan, Task 4 step 4). Runs on the host.
# Only reads (sysfs, i2cget); the drivers do the charging. About 5 min of charge, logged every 30 s.
# Mainline I2C buses: i2c-0 = TWL (0x4a: BCC at 0xaa), i2c-1 = gauge 0x55 and charger 0x6b.
# Usage: scripts/charge-test.sh [logdir]     Then, after the unplug test: scripts/charge-test.sh after
# Pass: bq24153-0 status "Charging", gauge current_now +250..+700 mA, reg 2 = 0x8e (4.20 V) and
# reg 5 bit 5 (LOW_CHG) = 0 after > 60 s, battery temperature up < 5 degC; unplug stops charging.
set -u
cd "$(dirname "$0")/.."
LOG=${2:-${1:-build/hw/charge-test-$(date +%Y%m%d-%H%M)}}
[ "${1:-}" = after ] && LOG=${2:-$(ls -dt build/hw/charge-test-* | head -1)}
mkdir -p "$LOG"
SSH="ssh -o UserKnownHostsFile=build/reference/known_hosts_debian -o HostKeyAlias=n9-debian root@192.168.2.15"

SNAP='
B=/sys/class/power_supply
snap() {
	r=""
	for n in 0 1 2 4 5 6; do r="$r $n=$(i2cget -f -y 1 0x6b $n)"; done
	echo "-- $1 t=$(cut -d" " -f1 /proc/uptime)s bcc=$(cat $B/twl5031-bcc-usb/online 2>&1)" \
	     "chg=$(cat $B/bq24153-0/status 2>&1) mode=$(cat $B/bq24153-0/mode 2>&1)" \
	     "V=$(cat $B/bq27521-0/voltage_now 2>&1) I=$(cat $B/bq27521-0/current_now 2>&1)" \
	     "T=$(cat $B/bq27521-0/temp 2>&1) cap=$(cat $B/bq27521-0/capacity 2>&1) regs:$r"
}
'

if [ "${1:-}" = after ]; then
	$SSH sh -s <<P | tee "$LOG/after-replug.log"
$SNAP
echo "== \$(date -Is)"
snap "after replug"
sleep 15; snap "after replug +15 s"
dmesg | grep -i -E 'bq2415|bq24153|twl5031|gadget.*(suspend|disconnect|config #)' | tail -25
P
	exit
fi

$SSH sh -s <<P | tee "$LOG/charge-test.log"
$SNAP
echo "== \$(date -Is) \$(uname -r)"
dmesg | grep -i -E 'bq2415|bq24153|twl5031'
ls \$B
for i in 0 1 2 3 4 5 6 7 8 9 10; do snap "\$((i * 30)) s"; [ \$i = 10 ] || sleep 30; done
dmesg | grep -i -E 'bq2415|bq24153|twl5031' | tail -10
P
echo "log: $LOG"
