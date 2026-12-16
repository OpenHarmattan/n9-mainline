#!/bin/sh
# Phase 0.3: read-only survey of the N9 under Harmattan. Writes nothing to the phone.
# Usage: scripts/phone-survey.sh [user@host]   (default user@192.168.2.15)
# Env:
#   SSH_CONFIG         ssh -F config (e.g. legacy algorithms for Harmattan OpenSSH 5.1)
#   SSH_ASKPASS etc.   standard OpenSSH env for the login password
#   DEVEL_SU_PASSWORD  password for devel-su when the login user is not root
# Commands that need root are run through devel-su when the login user is not root.
set -u
TARGET=${1:-user@192.168.2.15}
OUT="phone-data/survey-$(date +%Y%m%d-%H%M%S)"
mkdir -p "$OUT"

quote() { printf "'%s'" "$(printf '%s' "$1" | sed "s/'/'\\\\''/g")"; }

ssh_run() {
    if [ -n "${SSH_CONFIG:-}" ]; then
        ssh -F "$SSH_CONFIG" -o ConnectTimeout=10 "$TARGET" "$1"
    else
        ssh -o ConnectTimeout=10 "$TARGET" "$1"
    fi
}

REMOTE_UID=$(ssh_run 'id -u' 2>/dev/null | tr -d '\r')
if [ -z "$REMOTE_UID" ]; then
    echo "Cannot connect to $TARGET" >&2
    exit 1
fi

run() { # run <name> <command>
    echo ">> $1"
    if [ "$REMOTE_UID" = 0 ]; then
        ssh_run "$2" >"$OUT/$1.txt" 2>&1 || echo "   (exit $?, see $OUT/$1.txt)"
    else
        printf '%s\n' "${DEVEL_SU_PASSWORD:-}" |
            ssh_run "devel-su -c $(quote "$2")" >"$OUT/$1.txt" 2>&1 ||
            echo "   (exit $?, see $OUT/$1.txt)"
    fi
}

run cmdline        'cat /proc/cmdline'
run cpuinfo        'cat /proc/cpuinfo'
run version        'cat /proc/version; uname -a'
run mtd            'cat /proc/mtd'
run partitions     'cat /proc/partitions'
run fdisk          'fdisk -l /dev/mmcblk0 2>&1 || sfdisk -l /dev/mmcblk0'
run mounts         'cat /proc/mounts; df -h'
run dmesg          'dmesg'
run atags          'ls -l /proc/atags && od -A x -t x4 /proc/atags'
run i2c            'for d in /sys/bus/i2c/devices/*; do echo "$d $(cat $d/name 2>/dev/null)"; done'
run firmware       'ls -lR /lib/firmware'
run mxt-config     'ls -l /usr/share/mxt-config/configs/'
run sysinfo        'sysinfoclient -p /device/sw-release-ver /device/production-sn 2>&1; cat /etc/issue 2>&1; dpkg -l | grep -Ei "kernel|nolo|sw-release" 2>&1'
run battery        'cat /sys/class/power_supply/*/uevent 2>&1; bme_tool -s 2>&1 || true'
run tools          'for t in nanddump dd tar gzip sha256sum md5sum devel-su sudo base64; do printf "%s: " $t; command -v $t || echo missing; done'
echo "Saved to $OUT"
