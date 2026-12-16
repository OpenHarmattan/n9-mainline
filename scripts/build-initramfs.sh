#!/bin/sh
# Phase 1a: assemble the rescue initramfs tree in build/initramfs (run inside the container:
# scripts/dev.sh scripts/build-initramfs.sh). The kernel embeds it via CONFIG_INITRAMFS_SOURCE
# (build/initramfs + build/initramfs.list for device nodes); files owned by the build user
# become root through CONFIG_INITRAMFS_ROOT_UID/GID.
# SSH keys: every ~/.ssh/*.pub of the host user, copied to build/authorized_keys by the
# host-side wrapper (scripts/build.sh), or put there by hand.
set -eu
cd "$(dirname "$0")/.."
OUT=build/initramfs
KEYS=build/keys
rm -rf "$OUT"
mkdir -p "$OUT" "$KEYS"
cd "$OUT"
mkdir -p bin sbin usr/bin usr/sbin lib proc sys dev tmp run root/.ssh etc/dropbear var/log mnt
chmod 700 root root/.ssh
cp -a ../../initramfs/. .

# busybox (static) + applet links, from the busybox-static:armhf package in the image.
cp /bin/busybox bin/busybox
for a in $(qemu-arm-static bin/busybox --list-full); do
    [ -e "$a" ] || ln -s /bin/busybox "$a"
done
chmod 755 init    # our PID 1 (initramfs/init), not busybox init

# dropbear (dynamic) + the shared libs it needs, resolved from NEEDED entries.
cp /usr/sbin/dropbear usr/sbin/dropbear
LIBDIR=/usr/lib/arm-linux-gnueabihf
copy_needed() {
    for n in $(arm-linux-gnueabihf-readelf -d "$1" | sed -n 's/.*NEEDED.*\[\(.*\)\]/\1/p'); do
        [ -e "lib/$n" ] && continue
        src=$LIBDIR/$n
        [ -e "$src" ] || src=/lib/$n
        cp -L "$src" "lib/$n"
        copy_needed "lib/$n"
    done
}
copy_needed usr/sbin/dropbear
cp -L /lib/ld-linux-armhf.so.3 lib/ld-linux-armhf.so.3

# Persistent host key, so known_hosts stays valid across rebuilds.
[ -f ../keys/dropbear_ed25519_host_key ] || \
    qemu-arm-static /usr/bin/dropbearkey -t ed25519 -f ../keys/dropbear_ed25519_host_key
cp ../keys/dropbear_ed25519_host_key etc/dropbear/
chmod 600 etc/dropbear/dropbear_ed25519_host_key

if [ -s ../authorized_keys ]; then
    cp ../authorized_keys root/.ssh/authorized_keys
    chmod 600 root/.ssh/authorized_keys
else
    echo "WARNING: build/authorized_keys missing: SSH login will fail (telnet still works)" >&2
fi

cd ..
cat > initramfs.list <<'LIST'
dir /dev 0755 0 0
nod /dev/console 0600 0 0 c 5 1
nod /dev/null 0666 0 0 c 1 3
nod /dev/kmsg 0644 0 0 c 1 11
LIST
echo "initramfs: $(du -sh initramfs | cut -f1) in build/initramfs"
