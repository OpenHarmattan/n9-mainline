#!/bin/sh
# Bluetooth stress runs on the N9 (Bluetooth Stage 2 plan, Task 4). Runs on the host, drives the
# phone over SSH (the same line as scripts/bt-test.sh).
#   scripts/bt-stress.sh inquiry N     N rounds of a 10 s BR/EDR scan; ok = rounds that saw a device
#   scripts/bt-stress.sh power N       N bluetoothctl power off/on cycles, timed; ok = Powered: yes
#                                      after, and the cycle under 2 s
#   scripts/bt-stress.sh obex SIZE_MB  random file host -> phone (host/bt-peer.py obex-push, phone
#                                      bt-obex -s as n9) and phone -> host (bt-obex -p as n9; the
#                                      host accepts with its desktop agent or bt-peer.py obex-agent);
#                                      ok = sha256 match per direction
#   scripts/bt-stress.sh all           inquiry 100, power 12, obex 20
# Each mode writes $LOG/stress-<mode>.log, takes a bt-test.sh snap before and after, and ends with
#   stress <mode>: ok=<n> fail=<n> fe=<d> pe=<d> brk=<d> hcierr=<d>
# where d is the difference of the phone's counters across the run. $LOG as in bt-test.sh
# (BTLOG, else today's newest build/hw/bt-*). The logs hold BD addresses: they stay under build/hw/.
set -u
cd "$(dirname "$0")/.." || exit 1
if [ -n "${BTLOG:-}" ]; then
	LOG=$BTLOG
else
	# shellcheck disable=SC2012 # our own dir names, no odd characters
	LOG=$(ls -dt build/hw/bt-"$(date +%Y%m%d)"-* 2>/dev/null | head -1)
	[ -n "$LOG" ] || LOG=build/hw/bt-$(date +%Y%m%d-%H%M)
fi
export BTLOG="$LOG"
mkdir -p "$LOG"
SSH="ssh -o UserKnownHostsFile=build/reference/known_hosts_debian -o HostKeyAlias=n9-debian root@192.168.2.15"
# Runs a command as the phone's user n9 with its session bus (obexd lives there).
ASN9='runuser -u n9 -- env XDG_RUNTIME_DIR=/run/user/1000 DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus'

# Prints "fe pe brk hcierr": UART2's counters (absent = 0) and hci0's RX + TX errors.
counters() {
	$SSH sh -s <<'P'
l=$(grep -h '^1:' /proc/tty/driver/serial_8250 /proc/tty/driver/serial 2>/dev/null)
f() { v=$(echo "$l" | sed -n "s/.* $1:\([0-9]*\).*/\1/p"); echo "${v:-0}"; }
e=$(hciconfig hci0 2>/dev/null | sed -n 's/.*errors:\([0-9]*\).*/\1/p' | awk '{s+=$1} END {print s+0}')
echo "$(f fe) $(f pe) $(f brk) $e"
P
}

# start MODE: snap + counters; finish MODE OK FAIL: snap + summary line.
start() {
	MODE=$1
	OUT=$LOG/stress-$MODE.log
	: >"$OUT"
	scripts/bt-test.sh snap "stress-$MODE-before" >/dev/null
	# shellcheck disable=SC2046 # split the four numbers on purpose
	set -- $(counters)
	B_FE=${1:-0} B_PE=${2:-0} B_BRK=${3:-0} B_ERR=${4:-0}
	say "start $MODE $(date -Is)"
}
finish() {
	scripts/bt-test.sh snap "stress-$MODE-after" >/dev/null
	ok=$2 fail=$3
	# shellcheck disable=SC2046 # split the four numbers on purpose
	set -- $(counters)
	say "stress $MODE: ok=$ok fail=$fail fe=$((${1:-0} - B_FE)) pe=$((${2:-0} - B_PE))" \
		"brk=$((${3:-0} - B_BRK)) hcierr=$((${4:-0} - B_ERR))"
}
say() { echo "$*" | tee -a "$OUT"; }

do_inquiry() {
	n=${1:?inquiry N}
	start inquiry
	ok=0 fail=0 i=0
	while [ "$i" -lt "$n" ]; do
		i=$((i + 1))
		# bluetoothd clears RSSI when discovery stops, so a cached device shows up as [CHG] RSSI.
		seen=$($SSH 'timeout 12 bluetoothctl --timeout 10 scan bredr 2>&1' |
			sed -E "s/\x1b\[[0-9;]*m//g" |
			grep -E '\[(NEW|CHG)\] Device ([0-9A-F]{2}:){5}[0-9A-F]{2}' |
			grep -oE '([0-9A-F]{2}:){5}[0-9A-F]{2}' | sort -u | wc -l)
		if [ "$seen" -gt 0 ]; then ok=$((ok + 1)); else fail=$((fail + 1)); fi
		say "round $i devices=$seen"
	done
	finish inquiry "$ok" "$fail"
}

do_power() {
	n=${1:?power N}
	start power
	res=$($SSH sh -s "$n" <<'P'
i=0
while [ "$i" -lt "$1" ]; do
	i=$((i + 1))
	t0=$(date +%s%N)
	bluetoothctl power off >/dev/null 2>&1
	t1=$(date +%s%N)
	bluetoothctl power on >/dev/null 2>&1
	t2=$(date +%s%N)
	p=$(bluetoothctl show | grep -c 'Powered: yes')
	echo "cycle $i off_ms=$(( (t1 - t0) / 1000000 )) on_ms=$(( (t2 - t1) / 1000000 )) total_ms=$(( (t2 - t0) / 1000000 )) powered=$p"
done
P
)
	echo "$res" | while read -r line; do say "$line"; done
	ok=$(echo "$res" | awk '/^cycle/ { split($5, t, "="); split($6, p, "="); if (p[2] == 1 && t[2] < 2000) n++ } END { print n + 0 }')
	fail=$((n - ok))
	finish power "$ok" "$fail"
}

do_obex() {
	mb=${1:?obex SIZE_MB}
	start obex
	ok=0 fail=0
	host=$(bluetoothctl show | sed -n 's/^Controller \([0-9A-F:]*\).*/\1/p')
	phone=$($SSH "hciconfig hci0 | sed -n 's/.*BD Address: \([0-9A-F:]*\).*/\1/p'")
	[ -n "$host" ] && [ -n "$phone" ] || { say "no host or phone address"; finish obex 0 2; return 1; }

	# host -> phone
	f=$LOG/obex-h2p-$mb.bin
	head -c "$((mb * 1048576))" /dev/urandom >"$f"
	want=$(sha256sum <"$f" | cut -d' ' -f1)
	$SSH "rm -rf /home/n9/obex-in; mkdir -p /home/n9/obex-in; chown n9: /home/n9/obex-in;
		systemctl kill -s KILL n9-obex-srv 2>/dev/null; systemctl reset-failed n9-obex-srv 2>/dev/null; systemd-run --unit=n9-obex-srv sh -c 'yes | $ASN9 bt-obex -s /home/n9/obex-in'" >>"$OUT" 2>&1
	# bt-obex -s starts obexd on demand; a push before it registers OPP gets "Unable to find
	# service record". Wait until the adapter lists Object Push (up to 20 s).
	# shellcheck disable=SC2016 # expands on the phone
	$SSH 'for i in $(seq 20); do bluetoothctl show | grep -q "OBEX Object Push" && exit 0; sleep 1; done; exit 1' ||
		say "phone: no OBEX Object Push UUID after 20 s"
	t0=$(date +%s)
	host/bt-peer.py obex-push "$phone" "$f" >>"$OUT" 2>&1
	rc=$?
	t1=$(date +%s)
	got=$($SSH "sha256sum /home/n9/obex-in/$(basename "$f") 2>/dev/null || sha256sum /home/n9/.cache/obexd/$(basename "$f") 2>/dev/null" | cut -d' ' -f1)
	# bt-obex -s asks "Accept (yes/no)?" on stdin, hence the yes pipe, which ignores SIGTERM.
	$SSH 'systemctl kill -s KILL n9-obex-srv; systemctl reset-failed n9-obex-srv' >/dev/null 2>&1
	if [ "$rc" = 0 ] && [ "$got" = "$want" ]; then ok=$((ok + 1)); r=match; else fail=$((fail + 1)); r=MISMATCH; fi
	say "host->phone ${mb} MB rc=$rc sha256 $r in $((t1 - t0)) s (want $want got ${got:-none})"

	# phone -> host (accept on the host: the desktop's prompt, or bt-peer.py obex-agent)
	name=n9-p2h-$mb-$(date +%H%M%S).bin
	want=$($SSH "head -c $((mb * 1048576)) /dev/urandom >/home/n9/$name; chown n9: /home/n9/$name; sha256sum /home/n9/$name" | cut -d' ' -f1)
	say "phone->host: accept '$name' on the host now"
	t0=$(date +%s)
	$SSH "timeout 600 $ASN9 bt-obex -p $host /home/n9/$name" >>"$OUT" 2>&1
	rc=$?
	t1=$(date +%s)
	got=
	for d in "$HOME/Downloads" "$HOME/.cache/obexd" build/hw/bt-obex-in; do
		[ -f "$d/$name" ] && got=$(sha256sum <"$d/$name" | cut -d' ' -f1) && rm -f "$d/$name" && break
	done
	$SSH "rm -f /home/n9/$name"
	if [ "$got" = "$want" ]; then ok=$((ok + 1)); r=match; else fail=$((fail + 1)); r=MISMATCH; fi
	say "phone->host ${mb} MB rc=$rc sha256 $r in $((t1 - t0)) s (want $want got ${got:-none})"
	rm -f "$f"
	finish obex "$ok" "$fail"
}

case ${1:-} in
inquiry) do_inquiry "${2:-}" ;;
power) do_power "${2:-}" ;;
obex) do_obex "${2:-}" ;;
all) do_inquiry 100; do_power 12; do_obex 20 ;;
*)
	echo "usage: $0 inquiry N | power N | obex SIZE_MB | all   (log dir: \$BTLOG or build/hw/bt-*)" >&2
	exit 1
	;;
esac
