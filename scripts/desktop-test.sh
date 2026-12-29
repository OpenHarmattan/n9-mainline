#!/bin/sh
# Checks for the temporary LXQt desktop (docs/superpowers/specs/2026-12-29-n9-lxqt-design.md).
# Usage: scripts/desktop-test.sh offline   the files in $NFSROOT (default /srv/n9-rootfs), no phone
#        scripts/desktop-test.sh run      start the desktop on the phone (Debian, over USB) and check it, ~1 min
#        scripts/desktop-test.sh stop     stop it, start it again, kill X: the console must come back each time
#        scripts/desktop-test.sh scroll   CPU use over 10 s while somebody scrolls
# run, stop and scroll save their output in build/hw/desktop-<time>/. The desktop stays on after run,
# off after stop.
# Prints one ok/FAIL line per check; exits 1 if any failed.
# shellcheck disable=SC2016  # single-quoted commands are meant to expand on the phone
set -u
cd "$(dirname "$0")/.." || exit 1
NFSROOT=${NFSROOT:-/srv/n9-rootfs}
CONF=usr/local/share/n9-desktop
fails=0

# check TEXT COMMAND...: ok if the command succeeds.
check() {
    text=$1; shift
    if "$@" >/dev/null 2>&1; then echo "ok   $text"; else echo "FAIL $text"; fails=$((fails + 1)); fi
}
not() { ! "$@"; }

installed() {
    awk -v p="$1" 'BEGIN { RS = ""; FS = "\n"; rc = 1 }
        $1 == "Package: " p && /\nStatus: install ok installed/ { rc = 0 } END { exit rc }' \
        "$NFSROOT/var/lib/dpkg/status"
}
wanted() { find "$NFSROOT"/etc/systemd/system/*.wants -name "$1" | grep -q .; }
touch_cfg() { find "$NFSROOT/usr/lib/firmware" -name maxtouch.cfg | grep -q .; }
same() { cmp -s "rootfs/desktop/$1" "$NFSROOT/$1"; }

offline() {
    [ -x "$NFSROOT/usr/sbin/init" ] || { echo "FAIL $NFSROOT holds no rootfs"; exit 1; }
    for p in Xorg xinit startlxqt openbox onboard qterminal pcmanfm-qt chvt fgconsole; do
        check "program $p" test -x "$NFSROOT/usr/bin/$p"
    done
    for f in etc/systemd/system/n9-desktop.service etc/X11/xorg.conf.d/20-n9.conf \
        "$CONF/lxqt/lxqt.conf" "$CONF/lxqt/session.conf" "$CONF/lxqt/panel.conf" \
        "$CONF/openbox/rc.xml" "$CONF/pcmanfm-qt/lxqt/settings.conf" \
        "$CONF/autostart/lxqt-policykit-agent.desktop" "$CONF/autostart/lxqt-xscreensaver-autostart.desktop" \
        usr/share/glib-2.0/schemas/99_n9.gschema.override usr/local/share/applications/n9-keyboard.desktop \
        usr/local/libexec/n9-desktop-session usr/local/libexec/n9-desktop-ended usr/local/bin/n9-keyboard; do
        check "file $f" same "$f"
    done
    check "Qt can draw SVG icons (menu button)" installed qt6-svg-plugins
    check "scripts are executable" test -x "$NFSROOT/usr/local/libexec/n9-desktop-session" -a -x "$NFSROOT/usr/local/bin/n9-keyboard"
    check "Onboard's settings are compiled in" grep -q /usr/share/onboard/layouts/Small.onboard "$NFSROOT/usr/share/glib-2.0/schemas/gschemas.compiled"
    check "desktop does not start at boot" not wanted n9-desktop.service
    check "oFono does not start at boot" not wanted ofono.service
    check "no maxtouch.cfg" not touch_cfg
    check "no policy-rc.d left" not test -e "$NFSROOT/usr/sbin/policy-rc.d"
    check "phone's resolv.conf is back" cmp "$NFSROOT/etc/resolv.conf" rootfs/overlay/etc/resolv.conf
    for p in udisks2 lxqt-powermanagement; do check "$p is not installed" not installed "$p"; done
}

phone() {
    ssh -o ConnectTimeout=5 -o BatchMode=yes -o UserKnownHostsFile=build/reference/known_hosts_debian \
        -o HostKeyAlias=n9-debian root@192.168.2.15 "$@"
}
PROCS='Xorg|xinit|lxqt-.*|openbox|onboard|pcmanfm-qt|qterminal|dbus-run-sessio'
# Sourced by every script sent to the phone. cpu SECONDS: busy share of the whole CPU and of X.
REMOTE='
x() { runuser -u n9 -- env DISPLAY=:0 XAUTHORITY="$(ls -t /home/n9/.serverauth.* /home/n9/.Xauthority 2>/dev/null | head -1)" "$@"; }
ticks() { awk "/^cpu /{print \$2+\$3+\$4+\$7+\$8, \$5+\$6}" /proc/stat; }
xticks() { awk "{print \$14+\$15}" "/proc/$(pgrep -x Xorg)/stat"; }
cpu() {
    pgrep -x Xorg >/dev/null || { echo "X is not running"; return 1; }
    set -- "$1" $(ticks) $(xticks); sleep "$1"; set -- "$@" $(ticks) $(xticks)
    all=$(($5 + $6 - $2 - $3))
    echo "cpu total $((100 * ($5 - $2) / all)) % Xorg $((100 * ($7 - $4) / all)) %"
}
'
new_dir() { OUT=build/hw/desktop-$(date +%Y%m%d-%H%M%S)-$1; mkdir -p "$OUT"; echo "results: $OUT"; }
have() { grep -Eq "$1" "$OUT/$2"; }

start() {
    phone "$REMOTE"'
        echo "n9-desktop-test: start" >/dev/kmsg
        echo "mem before $(awk "/^MemAvailable/{print int(\$2/1024)}" /proc/meminfo) MB"
        t0=$(cut -d" " -f1 /proc/uptime)
        systemctl reset-failed n9-desktop 2>/dev/null
        systemctl start n9-desktop || echo "start failed"
        i=0
        while [ $i -lt 120 ]; do
            x xwininfo -root -tree 2>/dev/null | grep -q "480x56.*" && { echo "panel mapped"; break; }
            systemctl is-active -q n9-desktop || { echo "service ended"; break; }
            sleep 0.5; i=$((i + 1))
        done
        echo "start seconds $(awk -v a="$t0" "{print \$1 - a}" /proc/uptime)"' >"$OUT/start.txt" 2>&1
}

# kernel_log: what the kernel said since the last start; the marker proves that it was read.
kernel_log() {
    phone 'dmesg | tac | sed "/n9-desktop-test: start/q" | tac' >"$OUT/dmesg.txt" 2>&1
    check "the kernel log was read" have 'n9-desktop-test: start' dmesg.txt
    check "no new kernel warnings" not have 'WARNING|Framedone|timed out|Oops|BUG' dmesg.txt
}

run() {
    new_dir run
    phone true || { echo "FAIL no Debian on the phone"; exit 1; }
    start
    phone "$REMOTE"'
        sleep 5; cpu 20
        echo "mem after $(awk "/^MemAvailable/{print int(\$2/1024)}" /proc/meminfo) MB"
        echo "active vt $(cat /sys/class/tty/tty0/active)"
        for d in /sys/block/mmcblk*; do echo "block ${d##*/} ro $(cat "$d/ro")"; done
        grep mmcblk /proc/mounts | sed "s/^/mounted /"
        echo "ofono $(systemctl is-active ofono)"
        echo "--- X"; x xrandr; x xinput list; x xset q | grep -A3 DPMS
        echo "--- windows"; x xwininfo -root -tree
        echo "--- processes"; ps -eo user,rss,comm --sort=-rss | head -25
        true' >"$OUT/state.txt" 2>&1
    phone 'cat /home/n9/.local/share/xorg/Xorg.0.log /var/log/Xorg.0.log 2>/dev/null' >"$OUT/Xorg.0.log"
    phone 'journalctl -b -u n9-desktop --no-pager' >"$OUT/journal.txt" 2>&1
    check "the panel appears" have '^panel mapped' start.txt
    check "X uses modesetting" have 'modeset\(0\)' Xorg.0.log
    check "X runs at 480x854" have 'current 480 x 854' state.txt
    check "X has the touchscreen" have 'maXTouch' state.txt
    check "tty7 is in front" have '^active vt tty7' state.txt
    check "the eMMC is there and read-only" have '^block mmcblk[0-9]+ ro 1' state.txt
    check "nothing of the eMMC is writable" not have '^block mmcblk.* ro 0' state.txt
    check "nothing of the eMMC is mounted" not have '^mounted ' state.txt
    check "oFono is off" have '^ofono inactive' state.txt
    kernel_log
    grep -hE '^(start seconds|mem|cpu)' "$OUT/start.txt" "$OUT/state.txt" | tee "$OUT/summary.txt"
}

# down NAME: everything of the desktop is gone within 10 s and tty1 is in front.
down() {
    phone 'i=0; while pgrep -x "'"$PROCS"'" >/dev/null && [ $i -lt 20 ]; do sleep 0.5; i=$((i + 1)); done
        echo "left: $(pgrep -lx "'"$PROCS"'" | tr "\n" " ")"
        echo "session processes: $(for s in $(loginctl list-sessions --no-legend | awk "/ tty7 /{print \$1}"); do
            cat "/sys/fs/cgroup/user.slice/user-1000.slice/session-$s.scope/cgroup.procs"; done 2>/dev/null | tr "\n" " ")"
        echo "vt $(cat /sys/class/tty/tty0/active)"
        echo "service $(systemctl is-active n9-desktop)"' >"$OUT/$1.txt" 2>&1
    check "$1: no process left" have '^left: $' "$1.txt"
    check "$1: the login session is empty" have '^session processes: $' "$1.txt"
    check "$1: tty1 is in front" have '^vt tty1$' "$1.txt"
    check "$1: the service is not running" not have '^service (active|activating)' "$1.txt"
}

stop() {
    new_dir stop
    phone systemctl is-active -q n9-desktop || start
    phone systemctl stop n9-desktop; down stop
    check "stop: the service did not fail" have '^service inactive$' stop.txt
    start; check "it starts again" have '^panel mapped' start.txt
    phone pkill -KILL -x Xorg; sleep 3; down killed-X
    kernel_log
}

scroll() {
    new_dir scroll
    phone "$REMOTE cpu 10" | tee "$OUT/summary.txt"
    check "measured" have '^cpu total' summary.txt
}

case ${1:-} in
offline) offline ;;
run) run ;;
stop) stop ;;
scroll) scroll ;;
*) echo "usage: $0 offline|run|stop|scroll" >&2; exit 2 ;;
esac
echo "$fails failed"
[ "$fails" = 0 ]
