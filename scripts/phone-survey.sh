#!/bin/sh
# Phase 0.3: read-only survey of the N9 under Harmattan. Writes nothing to the phone.
# Usage: scripts/phone-survey.sh [user@host]   (default root@192.168.2.15)
# Commands that need root are run through devel-su when the login user is not root.
set -u
TARGET=${1:-root@192.168.2.15}
OUT="phone-data/survey-$(date +%Y%m%d-%H%M%S)"
mkdir -p "$OUT"
run() { # run <name> <command>
    echo ">> $1"
    ssh -o ConnectTimeout=10 "$TARGET" "$2" >"$OUT/$1.txt" 2>&1 || echo "   (exit $?, see $OUT/$1.txt)"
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
run tools          'for t in nanddump dd tar gzip sha256sum md5sum devel-su sudo; do printf "%s: " $t; command -v $t || echo missing; done'
echo "Saved to $OUT"
