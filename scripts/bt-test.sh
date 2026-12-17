#!/bin/sh
# Bluetooth checks on the N9 under Debian (Bluetooth plan, Tasks 2-5). Runs on the host.
#   scripts/bt-test.sh snap [label]    append a snapshot to $LOG/snap.log: uname, hciconfig -a,
#                                      UART2's line in /proc/tty/driver/serial_8250 (7.4; was
#                                      .../serial; fe/pe/oe shown only when nonzero),
#                                      UART2 runtime PM status, rfkill, the last Bluetooth dmesg
#   scripts/bt-test.sh shell [label]   run stdin on the phone as root, tee to $LOG/<label>.log
# $LOG = $BTLOG, else the newest build/hw/bt-* from today, else a new build/hw/bt-<date>-<time>/.
# The logs hold BD addresses and inquiry results: they stay under build/hw/ (gitignored), never
# in a commit or docs/HANDOFF.md.
set -u
cd "$(dirname "$0")/.."
CMD=${1:-}
LABEL=${2:-$CMD}
if [ -n "${BTLOG:-}" ]; then
	LOG=$BTLOG
else
	LOG=$(ls -dt build/hw/bt-"$(date +%Y%m%d)"-* 2>/dev/null | head -1)
	[ -n "$LOG" ] || LOG=build/hw/bt-$(date +%Y%m%d-%H%M)
fi
mkdir -p "$LOG"
SSH="ssh -o UserKnownHostsFile=build/reference/known_hosts_debian -o HostKeyAlias=n9-debian root@192.168.2.15"

case $CMD in
snap)
	$SSH sh -s <<P >>"$LOG/snap.log" 2>&1
echo "==== $LABEL \$(date -Is) \$(uname -r)"
echo "-- hciconfig"; hciconfig -a hci0 2>&1
echo "-- uart2 (fe/pe/oe/brk printed only when nonzero)"; grep -h '^1:' /proc/tty/driver/serial_8250 /proc/tty/driver/serial 2>/dev/null
echo "-- uart2 pm: \$(cat /sys/bus/platform/devices/4806c000.serial/power/runtime_status 2>&1)"
echo "-- rfkill"; rfkill list bluetooth 2>&1
echo "-- dmesg"; dmesg | grep -i -E 'nokia|hci0|bluetooth|Frame reassembly' | tail -30
P
	rc=$?
	echo "snap '$LABEL' -> $LOG/snap.log (ssh exit $rc)"
	exit $rc
	;;
shell)
	$SSH sh -s 2>&1 | tee "$LOG/$LABEL.log"
	;;
*)
	echo "usage: $0 snap|shell [label]   (log dir: \$BTLOG or build/hw/bt-*)" >&2
	exit 1
	;;
esac
