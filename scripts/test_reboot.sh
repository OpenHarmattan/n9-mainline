#!/bin/sh
# Test scripts/reboot-test.sh without a phone: fake ssh, waiter and USB tree. Run: sh scripts/test_reboot.sh
set -eu
cd "$(dirname "$0")/.."
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
mkdir -p "$T/bin" "$T/usb"; echo image >"$T/image"
# ssh: "reboot" counts a reboot; anything else reports a boot ID that follows the count
cat >"$T/bin/ssh" <<'S'
#!/bin/sh
n=$(cat "$T/n" 2>/dev/null || echo 0)
case "$*" in
*do_reboot*|*do_sysrq*) echo $((n + 1)) >"$T/n"
    case "$*" in *do_sysrq*) echo sysrq ;; *) echo reboot ;; esac >>"$T/order"
    if [ "$MODE" = harmattan ]; then mkdir -p "$T/usb/8-4"; echo 0421 >"$T/usb/8-4/idVendor"; echo 0519 >"$T/usb/8-4/idProduct"; fi ;;
*) [ "$MODE" = sameid ] && n=0; echo "id-$n 7.4.0-n9+ up 9 rstst 0x2" ;;
esac
S
# waiter: the first call boots, later ones wait for a reboot
cat >"$T/bin/waiter" <<'S'
#!/bin/sh
[ -e "$T/first" ] || { : >"$T/first"; exit 0; }
if [ "$MODE" = later ]; then    # the first reset is quick, the next one hangs
    [ -e "$T/second" ] && exec sleep 20
    : >"$T/second"; sleep 0.2; exit 0
fi
case $MODE in good|sameid) sleep 0.2; exit 0 ;; slow) sleep 3; exit 0 ;; *) exec sleep 20 ;; esac
S
chmod +x "$T"/bin/*
bad=0
export T WAITER="$T/bin/waiter" USB="$T/usb" OUT="$T/out" BACK=4 SLOW=2 UP=5
PATH=$T/bin:$PATH
run() {     # MODE, expected exit status, expected text
    rm -rf "$T/n" "$T/first" "$T/second" "$T/order" "$T/usb/8-4" "$T/out"
    st=0
    MODE=$1 scripts/reboot-test.sh "$T/image" 2 >"$T/log" 2>&1 || st=$?
    if [ "$st" = "$2" ] && grep -q "$3" "$T/log"; then echo "ok: $1"
    else echo "FAIL: $1: exit $st, wanted $2 and '$3'"; cat "$T/log"; bad=1; fi
}
run good 0 '^SUMMARY: sysrq-b and 2 of 2 reboots NOLO, 0 slow'
[ "$(tr '\n' ' ' <"$T/order")" = "sysrq reboot reboot " ] || { echo "FAIL: order $(cat "$T/order")"; bad=1; }
run slow 6 'SLOW'
[ "$(cat "$T/order")" = sysrq ] || { echo "FAIL: went on after a slow sysrq-b"; bad=1; }
run later 4 'round 1: DEAD'
run harmattan 3 'HARMATTAN (0421:0519)'
run dead 4 'DEAD'
run sameid 5 'same boot ID'
if pgrep -f "$T/bin/waiter" >/dev/null; then echo "FAIL: a waiter was left running"; bad=1; fi
exit $bad
