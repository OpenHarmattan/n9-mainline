#!/bin/sh
# RAM-boot a kernel on the N9 through NOLO. Writes nothing to the phone (safety rule 2).
# Usage: scripts/boot.sh [image]
#   image defaults to build/zImage-n9 (zImage + appended omap3-n9.dtb, built-in initramfs)
# No command line is sent: on NOLO 2.3.6, `0xFFFF -b "<cmdline>"` never reached Linux userspace
# (four tries, one with the known-good reference kernel), a bare `-b` always did. The kernel's
# cmdline is built in (CONFIG_CMDLINE_FORCE, kernel/n9.config).
# Start it, then power the phone off and plug USB in: 0xFFFF waits for NOLO (0421:0105).
set -eu
cd "$(dirname "$0")/.."
mkdir -p build/reference    # the test scripts keep the phone's SSH host keys there
IMG=${1:-build/zImage-n9}
FLASHER=external/0xFFFF/src/0xFFFF
[ -f "$IMG" ] || { echo "no image $IMG (run scripts/dev.sh scripts/build-kernel.sh)" >&2; exit 1; }
echo "image:   $IMG ($(stat -c %s "$IMG") bytes, sha256 $(sha256sum "$IMG" | cut -c1-16))"
echo "Power the phone off, then plug in USB. Waiting for NOLO..."
"$FLASHER" -m kernel:"$IMG" -l -b
echo "Booted. Expect USB 1d6b:0104 (gadget MAC 02:4e:39:00:00:02) on the host, then SSH (README, step 7)"
echo "(fallback: telnet 192.168.2.15; no reply in ~1 min = see docs/hardware/boot.md)"
