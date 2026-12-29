#!/bin/bash
# Extract the stock vibration daemon from a backup of the phone and build the recording shim.
# Usage: scripts/vibra-host/setup.sh P2_IMAGE   (emmc/mmcblk0p2.img of scripts/backup-phone.sh)
# Host only. Nokia's files stay under build/ and are never committed.
set -euo pipefail
cd "$(dirname "$0")/../.."
img=${1:?give the p2 image: backups/.../emmc/mmcblk0p2.img}
out=${VIBRA_DIR:-build/vibra-host}; r=$out/root
case $out in /*) echo 'VIBRA_DIR must be relative to the project' >&2; exit 1;; esac
mkdir -p "$r"/{lib,usr/{bin,lib,sbin},etc/immvibed,dev,proc,tmp,var,log,host} "$out"/{info,log}
get() { mkdir -p "$r$(dirname "$1")"; debugfs -c -R "dump \"$1\" \"$r$1\"" "$img" 2>/dev/null; test -s "$r$1" || echo "empty: $1"; }
for f in ld libc libpthread librt libdl libm; do get /lib/$f-2.10.1.so; done
get /lib/libgcc_s.so.1; get /usr/sbin/immvibed; get /usr/lib/libimmvibe.so.0.0.0; get /etc/immvibed/pparam_Maemo_RM-696.so
chmod +x "$r/lib/ld-2.10.1.so" "$r/usr/sbin/immvibed"
ln -sf ld-2.10.1.so "$r/lib/ld-linux.so.3"; ln -sf libc-2.10.1.so "$r/lib/libc.so.6"; ln -sf libm-2.10.1.so "$r/lib/libm.so.6"
ln -sf libpthread-2.10.1.so "$r/lib/libpthread.so.0"; ln -sf librt-2.10.1.so "$r/lib/librt.so.1"; ln -sf libdl-2.10.1.so "$r/lib/libdl.so.2"
ln -sf libimmvibe.so.0.0.0 "$r/usr/lib/libimmvibe.so.0"; ln -sf pparam_Maemo_RM-696.so "$r/etc/immvibed/pparam_Maemo"
debugfs -c -R "rdump /var/lib/dpkg/info $out/info" "$img" 2>/dev/null
grep -rh '\.ivt$' "$out/info" --include='*.list' | sort -u | while read -r f; do get "$f"; done
(cd "$r"; find usr/share -name '*.ivt' -size +0 | sort) > "$out/ivts.txt"
scripts/dev.sh sh -ec 'cd "/work/$1"; s=/work/scripts/vibra-host
c="arm-linux-gnueabihf-gcc -O1 -march=armv7-a -mfpu=vfpv3 -mfloat-abi=softfp -fno-stack-protector -fno-builtin -w -nostdlib"
$c -fPIC -shared -Wl,-soname,libsysinfo.so.0 -o usr/lib/libsysinfo.so.0 $s/shim.c lib/libc-2.10.1.so
$c -marm -no-pie -Wl,--dynamic-linker=/lib/ld-linux.so.3 -Wl,--allow-shlib-undefined -Wl,--hash-style=both -o usr/bin/client $s/client.c usr/lib/libimmvibe.so.0.0.0 -Wl,--no-as-needed lib/librt-2.10.1.so lib/libpthread-2.10.1.so lib/libc-2.10.1.so lib/libgcc_s.so.1' sh "$r"
echo "Ready: $out"
