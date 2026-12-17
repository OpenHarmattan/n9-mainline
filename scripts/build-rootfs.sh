#!/bin/sh
# Phase 1b: build the Debian 13 (trixie) armhf rootfs and install it as the N9's NFS root.
# Run on the host as the normal user: scripts/build-rootfs.sh [build|install|modules|firmware|all]  (default all)
#   build    mmdebstrap -> build/rootfs/trixie-armhf.tar (root-owned files, so this runs in a
#            privileged root container; the host's qemu binfmt (flag F) runs the armhf hooks)
#   install  unpack the tarball into $NFSROOT (default /srv/n9-rootfs) and copy the kernel
#            modules from build/modules. $NFSROOT must exist and be empty, unless FORCE=1,
#            which wipes it first (any changes made on the phone are lost).
#   modules  replace only the kernel modules in $NFSROOT with build/modules (after a kernel
#            rebuild; keeps everything else in the NFS root).
#   firmware copy the Bluetooth firmware (nokia/ti1273*.bin) from the phone's firmware harvest
#            ($FWTAR) into $NFSROOT/usr/lib/firmware/nokia/. Nokia's files: never committed.
#            install runs it too (a missing tarball is only a warning there).
# The host side of NFS (directory, export, nfs-server) is host/n9-nfs-setup.sh, run with sudo.
set -eu
cd "$(dirname "$0")/.."
NFSROOT=${NFSROOT:-/srv/n9-rootfs}
TAR=build/rootfs/trixie-armhf.tar
STEP=${1:-all}
FWTAR=${FWTAR:-firmware/n9-20261216-200141/firmware-stock.tar.gz}

# Extra docker args first (the install step mounts $NFSROOT; build must not, or docker would
# create it as root), then the command.
in_root_container() {
    docker build -q -t n9-build --build-arg UID="$(id -u)" --build-arg GID="$(id -g)" docker >/dev/null
    docker run --rm --privileged -v "$PWD:/work" -w /work "$@"
}

if [ "$STEP" = inner-build ]; then
    mkdir -p build/rootfs
    mmdebstrap --arch=armhf --variant=minbase --mode=root --format=tar \
        --include=systemd-sysv,udev,dbus,systemd-timesyncd,openssh-server,busybox,kmod,iproute2,iputils-ping,netbase,ca-certificates,procps,less,nano,psmisc,util-linux,i2c-tools,bluez,bluez-obexd,bluez-tools,pipewire,wireplumber,pipewire-audio,libspa-0.2-bluetooth,dbus-user-session,libpam-systemd,rfkill,evtest \
        --customize-hook='/work/scripts/build-rootfs.sh inner-customize "$1"' \
        trixie "$TAR.tmp" \
        "deb http://deb.debian.org/debian trixie main" \
        "deb http://deb.debian.org/debian trixie-updates main" \
        "deb http://security.debian.org/debian-security trixie-security main"
    mv "$TAR.tmp" "$TAR"
    chown "$(stat -c %u:%g /work)" build/rootfs "$TAR"
    exit 0
fi

if [ "$STEP" = inner-customize ]; then
    R=$2
    cp -a rootfs/overlay/. "$R/"
    # cp -a also gives $R itself the overlay's (host user's) owner; mmdebstrap then packs every
    # file as root:root (--owner=0), losing e.g. root:shadow and n9's home. Give it back.
    chown root:root "$R"
    chown -R root:root "$R/etc"
    # Root: SSH key only, no password.
    install -d -m 700 "$R/root/.ssh"
    install -m 600 build/authorized_keys "$R/root/.ssh/authorized_keys"
    chroot "$R" passwd -l root >/dev/null
    chroot "$R" systemctl enable n9-watchdog@watchdog0.service n9-watchdog@watchdog1.service
    # User n9 for PipeWire, WirePlumber and obexd (their user units skip root): SSH key only,
    # lingering so systemd --user runs without a login.
    chroot "$R" useradd -m -u 1000 -s /bin/bash -G bluetooth,audio n9
    chroot "$R" passwd -l n9 >/dev/null
    install -d -m 700 -o 1000 -g 1000 "$R/home/n9/.ssh"
    install -m 600 -o 1000 -g 1000 build/authorized_keys "$R/home/n9/.ssh/authorized_keys"
    install -d "$R/var/lib/systemd/linger"
    : >"$R/var/lib/systemd/linger/n9"
    # A fresh machine-id on first boot.
    : >"$R/etc/machine-id"
    rm -f "$R/var/lib/dbus/machine-id"
    exit 0
fi

if [ "$STEP" = inner-modules ]; then
    [ -x /target/sbin/init ] || { echo "$NFSROOT holds no rootfs (run install first)" >&2; exit 1; }
    for d in build/modules/lib/modules/*/; do
        rel=$(basename "$d")
        rm -rf "/target/usr/lib/modules/$rel"
        mkdir -p /target/usr/lib/modules
        cp -a "$d" "/target/usr/lib/modules/$rel"
        chown -R root:root "/target/usr/lib/modules/$rel"
        echo "modules: $rel ($(find "/target/usr/lib/modules/$rel" -name '*.ko*' | wc -l) modules)"
    done
    exit 0
fi

if [ "$STEP" = inner-firmware ]; then
    [ -x /target/sbin/init ] || { echo "$NFSROOT holds no rootfs (run install first)" >&2; exit 1; }
    t=$(mktemp -d)
    tar -C "$t" -xzf "$FWTAR" --wildcards 'lib/firmware/ti1273*.bin'
    install -d -o root -g root /target/usr/lib/firmware/nokia
    for f in "$t"/lib/firmware/ti1273*.bin; do
        install -m 644 -o root -g root "$f" /target/usr/lib/firmware/nokia/
        echo "firmware: nokia/$(basename "$f")"
    done
    rm -rf "$t"
    exit 0
fi

if [ "$STEP" = inner-install ]; then
    if [ -n "$(ls -A /target)" ]; then
        [ "${FORCE:-0}" = 1 ] || { echo "$NFSROOT is not empty (FORCE=1 wipes it)" >&2; exit 1; }
        find /target -mindepth 1 -maxdepth 1 -exec rm -rf {} +
    fi
    tar -C /target --numeric-owner -xpf "$TAR"
    if [ -d build/modules/lib/modules ]; then
        mkdir -p /target/usr/lib/modules
        cp -a build/modules/lib/modules/. /target/usr/lib/modules/
        chown -R root:root /target/usr/lib/modules
        echo "modules: $(ls build/modules/lib/modules)"
    else
        echo "WARNING: no build/modules (run scripts/dev.sh scripts/build-kernel.sh)" >&2
    fi
    echo "installed into $NFSROOT: $(du -sh /target | cut -f1)"
    exit 0
fi

[ -s build/authorized_keys ] || { echo "build/authorized_keys missing" >&2; exit 1; }
case $STEP in
build)   mkdir -p build/rootfs; in_root_container n9-build scripts/build-rootfs.sh inner-build ;;
install) [ -d "$NFSROOT" ] || { echo "$NFSROOT missing: run sudo host/n9-nfs-setup.sh" >&2; exit 1; }
         in_root_container -v "$NFSROOT:/target" n9-build env FORCE="${FORCE:-0}" NFSROOT="$NFSROOT" scripts/build-rootfs.sh inner-install
         if [ -s "$FWTAR" ]; then "$0" firmware
         else echo "WARNING: no $FWTAR: no Bluetooth firmware (FWTAR=... $0 firmware)" >&2; fi ;;
firmware) [ -s "$FWTAR" ] || { echo "$FWTAR missing (set FWTAR)" >&2; exit 1; }
         [ -d "$NFSROOT" ] || { echo "$NFSROOT missing: run sudo host/n9-nfs-setup.sh" >&2; exit 1; }
         in_root_container -v "$NFSROOT:/target" n9-build env NFSROOT="$NFSROOT" FWTAR="$FWTAR" scripts/build-rootfs.sh inner-firmware ;;
all)     "$0" build && "$0" install ;;
modules) [ -d build/modules/lib/modules ] || { echo "no build/modules (run scripts/dev.sh scripts/build-kernel.sh)" >&2; exit 1; }
         in_root_container -v "$NFSROOT:/target" n9-build env NFSROOT="$NFSROOT" scripts/build-rootfs.sh inner-modules ;;
*)       echo "usage: $0 [build|install|modules|firmware|all]" >&2; exit 1 ;;
esac
