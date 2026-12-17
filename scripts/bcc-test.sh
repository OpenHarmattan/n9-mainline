#!/bin/sh
# TWL5031 BCC check on the N9 under Debian (battery plan, Task 3 step 4). Runs on the host.
# Chip registers are only read (i2cget); the one change is unbinding and rebinding the gauge
# driver, to see the BCC open its switch when the guard loses the gauge.
# Mainline I2C buses: i2c-0 = TWL (0x4a: BCC at 0xaa), i2c-1 = gauge 0x55 and charger 0x6b.
# Usage: scripts/bcc-test.sh [logdir]     Then, for the unplug test: scripts/bcc-test.sh after
set -u
cd "$(dirname "$0")/.."
LOG=${2:-${1:-build/hw/bcc-test-$(date +%Y%m%d-%H%M)}}
[ "${1:-}" = after ] && LOG=${2:-$(ls -dt build/hw/bcc-test-* | head -1)}
mkdir -p "$LOG"
SSH="ssh -o UserKnownHostsFile=build/reference/known_hosts_debian -o HostKeyAlias=n9-debian root@192.168.2.15"

if [ "${1:-}" = after ]; then
	$SSH sh -s <<'P' | tee "$LOG/after-replug.log"
B=/sys/class/power_supply
echo "== $(date -Is) up $(cut -d' ' -f1 /proc/uptime)s"
echo "online=$(cat $B/twl5031-bcc-usb/online) ctrl2=$(i2cget -f -y 0 0x4a 0xab) sts=$(i2cget -f -y 0 0x4a 0xac) chg0=$(i2cget -f -y 1 0x6b 0) I=$(cat $B/bq27521-0/current_now)"
journalctl -k -b --no-pager -o short-monotonic | grep -E 'twl5031|bcc' | tail -20
P
	exit
fi

$SSH sh -s <<'P' | tee "$LOG/bcc-test.log"
B=/sys/class/power_supply
G=/sys/bus/i2c/drivers/bq27xxx-battery
snap() {
	echo "-- $1 t=$(cut -d' ' -f1 /proc/uptime)s online=$(cat $B/twl5031-bcc-usb/online 2>&1)" \
	     "cmax=$(cat $B/twl5031-bcc-usb/current_max 2>&1)" \
	     "ctrl1=$(i2cget -f -y 0 0x4a 0xaa) ctrl2=$(i2cget -f -y 0 0x4a 0xab)" \
	     "sts=$(i2cget -f -y 0 0x4a 0xac) chg0=$(i2cget -f -y 1 0x6b 0)" \
	     "V=$(cat $B/bq27521-0/voltage_now 2>&1) I=$(cat $B/bq27521-0/current_now 2>&1)"
}
echo "== $(date -Is) $(uname -r)"
dmesg | grep -i -E 'twl5031|bcc'
ls $B
snap "probe"
sleep 30; snap "30 s"
sleep 30; snap "60 s"
echo "== unbind the gauge"
echo -n 1-0055 > $G/unbind
sleep 6; snap "gauge unbound +6 s"
sleep 6; snap "gauge unbound +12 s"
echo "== rebind the gauge"
echo -n 1-0055 > $G/bind
sleep 7; snap "gauge rebound +7 s"
sleep 30; snap "gauge rebound +37 s"
dmesg | grep -i -E 'twl5031|bcc' | tail -10
P
echo "log: $LOG"
