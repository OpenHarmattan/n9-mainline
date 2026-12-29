#!/bin/sh
# Build the Debian 13 (trixie) armhf rootfs and install it as the N9's NFS root.
# Run on the host as the normal user: scripts/build-rootfs.sh [build|install|modules|firmware|packages|ofono|callaudio|desktop|all]
# (default all)
#   build    mmdebstrap -> build/rootfs/trixie-armhf.tar (root-owned files, so this runs in a
#            privileged root container; the host's qemu binfmt (flag F) runs the armhf hooks)
#   install  unpack the tarball into $NFSROOT (default /srv/n9-rootfs) and copy the kernel
#            modules from build/modules. $NFSROOT must exist and be empty, unless FORCE=1,
#            which wipes it first (any changes made on the phone are lost).
#   modules  replace only the kernel modules in $NFSROOT with build/modules (after a kernel
#            rebuild; keeps everything else in the NFS root).
#   firmware copy the Bluetooth firmware (nokia/ti1273*.bin) from the phone's firmware harvest
#            ($FWTAR, made by scripts/backup-phone.sh) into $NFSROOT/usr/lib/firmware/nokia/. Nokia's files: never committed.
#            Also this phone's Wi-Fi NVS, build/wifi/wl127x-nvs.bin (scripts/wifi-nvs.py, from the
#            CAL backup), into $NFSROOT/usr/lib/firmware/updates/ti-connectivity/ so it wins over
#            firmware-ti-connectivity's placeholder (a missing file is only a warning).
#            install runs it too (a missing tarball is only a warning there).
#   packages add non-free-firmware to $NFSROOT's sources and apt-get install $PACKAGES into it
#            (chroot; the host's qemu binfmt runs armhf). For packages added after the build.
#   ofono    install the patched daemon, build/ofono/ofonod (scripts/build-ofono.sh), as
#            /usr/local/sbin/ofonod and make ofono.service use it. Debian's own file stays.
#            install runs it too (a missing build is only a warning there).
#   callaudio install call sound: build/callaudio/n9-callpipe (scripts/build-callaudio.sh) as
#            /usr/local/libexec/n9-callpipe, the service n9-callaudio (it starts with oFono), the
#            udev rule for /dev/cmt_speech, the UCM file with the earpiece and WirePlumber's rules.
#            install runs it too (a missing build is only a warning there).
#   desktop  temporary LXQt test desktop: archive $NFSROOT once to build/rootfs/nfsroot-before-desktop.tar.zst,
#            then add $DESKTOP_PACKAGES and rootfs/desktop/. Not part of all. Not while the phone runs from
#            $NFSROOT. Undo: empty $NFSROOT and unpack the archive (as root, tar --numeric-owner -xp).
# The host side of NFS (directory, export, nfs-server) is host/n9-nfs-setup.sh, run with sudo.
set -eu
cd "$(dirname "$0")/.."
NFSROOT=${NFSROOT:-/srv/n9-rootfs}
TAR=build/rootfs/trixie-armhf.tar
STEP=${1:-all}
FWTAR=${FWTAR:-firmware/firmware-stock.tar.gz}
NVS=build/wifi/wl127x-nvs.bin
# Wi-Fi: firmware (wl127x-fw-5-sr.bin, non-free-firmware) and tools; also in the build's --include.
PACKAGES="firmware-ti-connectivity iw wpasupplicant iperf3 alsa-utils alsa-ucm-conf python3-evdev ofono python3-dbus python3-gi"
DESKTOP_PACKAGES="lxqt-core openbox qterminal pcmanfm-qt onboard xserver-xorg-core xserver-xorg-input-libinput
xserver-xorg-legacy xinit x11-xserver-utils xinput x11-utils kbd qt6-svg-plugins breeze-icon-theme fonts-dejavu-core lxqt-themes"
BEFORE=build/rootfs/nfsroot-before-desktop.tar.zst
PACKAGES_CSV=$(echo "$PACKAGES" | tr ' ' ,)

# Extra docker args first (the install step mounts $NFSROOT; build must not, or docker would
# create it as root), then the command.
in_root_container() {
    docker build -q -t n9-build --build-arg UID="$(id -u)" --build-arg GID="$(id -g)" docker >/dev/null
    docker run --rm --privileged -v "$PWD:/work" -w /work "$@"
}

if [ "$STEP" = inner-build ]; then
    mkdir -p build/rootfs
    # shellcheck disable=SC2016  # mmdebstrap supplies $1 to the customize hook
    mmdebstrap --arch=armhf --variant=minbase --mode=root --format=tar \
        --include=systemd-sysv,udev,dbus,systemd-timesyncd,openssh-server,busybox,kmod,iproute2,iputils-ping,netbase,ca-certificates,procps,less,nano,psmisc,util-linux,i2c-tools,bluez,bluez-obexd,bluez-tools,pipewire,wireplumber,pipewire-audio,libspa-0.2-bluetooth,dbus-user-session,libpam-systemd,rfkill,evtest,"$PACKAGES_CSV" \
        --customize-hook='/work/scripts/build-rootfs.sh inner-customize "$1"' \
        trixie "$TAR.tmp" \
        "deb http://deb.debian.org/debian trixie main non-free-firmware" \
        "deb http://deb.debian.org/debian trixie-updates main non-free-firmware" \
        "deb http://security.debian.org/debian-security trixie-security main non-free-firmware"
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
    (cd rootfs/overlay && find . -mindepth 1) | while read -r p; do
        chown -h root:root "$R/$p"
    done
    # Root: SSH key only, no password.
    install -d -m 700 "$R/root/.ssh"
    install -m 600 build/authorized_keys "$R/root/.ssh/authorized_keys"
    chroot "$R" passwd -l root >/dev/null
    chroot "$R" systemctl enable n9-watchdog@watchdog0.service n9-watchdog@watchdog1.service
    # The modem stays off until somebody starts oFono (scripts/modem-test.sh).
    chroot "$R" systemctl disable ofono.service dundee.service ofono-fcc-unlock.service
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

if [ "$STEP" = inner-nvs ]; then
    [ -x /target/sbin/init ] || { echo "$NFSROOT holds no rootfs (run install first)" >&2; exit 1; }
    install -d -o root -g root /target/usr/lib/firmware/updates/ti-connectivity
    install -m 644 -o root -g root "$NVS" /target/usr/lib/firmware/updates/ti-connectivity/wl127x-nvs.bin
    echo "firmware: updates/ti-connectivity/wl127x-nvs.bin"
    exit 0
fi

if [ "$STEP" = inner-packages ]; then
    [ -x /target/sbin/init ] || { echo "$NFSROOT holds no rootfs (run install first)" >&2; exit 1; }
    sed -i '/^deb /{/non-free-firmware/!s/$/ non-free-firmware/}' /target/etc/apt/sources.list
    # The container's DNS, /proc and /dev for apt, and no service starts in the chroot.
    cp -p /target/etc/resolv.conf /tmp/resolv.conf.n9
    cp /etc/resolv.conf /target/etc/resolv.conf
    mount -t proc proc /target/proc
    mount --bind /dev /target/dev
    printf '#!/bin/sh\nexit 101\n' >/target/usr/sbin/policy-rc.d
    chmod 755 /target/usr/sbin/policy-rc.d
    rc=0
    chroot /target sh -c "apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y $PACKAGES" || rc=$?
    chroot /target systemctl disable ofono.service dundee.service ofono-fcc-unlock.service || rc=$?
    rm -f /target/usr/sbin/policy-rc.d
    umount /target/dev /target/proc
    cp -p /tmp/resolv.conf.n9 /target/etc/resolv.conf
    exit $rc
fi

if [ "$STEP" = inner-desktop ]; then
    [ -x /target/sbin/init ] || { echo "$NFSROOT holds no rootfs (run install first)" >&2; exit 1; }
    cp -p /target/etc/resolv.conf /tmp/resolv.conf.n9
    # Put the root back in order however this ends.
    trap 'rc=$?; set +e; rm -f /target/usr/sbin/policy-rc.d; cp -p /tmp/resolv.conf.n9 /target/etc/resolv.conf; umount /target/dev /target/proc; exit $rc' EXIT
    cp /etc/resolv.conf /target/etc/resolv.conf
    mount -t proc proc /target/proc
    mount --bind /dev /target/dev
    printf '#!/bin/sh\nexit 101\n' >/target/usr/sbin/policy-rc.d
    chmod 755 /target/usr/sbin/policy-rc.d
    chroot /target apt-get update
    # shellcheck disable=SC2086  # a word list
    DEBIAN_FRONTEND=noninteractive chroot /target apt-get install -y --no-install-recommends $DESKTOP_PACKAGES
    (cd rootfs/desktop && find . -type f) | while read -r f; do
        mode=644; [ -x "rootfs/desktop/$f" ] && mode=755
        install -D -m "$mode" -o root -g root "rootfs/desktop/$f" "/target/$f"
    done
    chroot /target glib-compile-schemas /usr/share/glib-2.0/schemas
    chroot /target usermod -aG video,input n9
    chroot /target systemctl disable ofono.service dundee.service ofono-fcc-unlock.service
    exit 0
fi

if [ "$STEP" = inner-ofono ]; then
    [ -x /target/sbin/init ] || { echo "$NFSROOT holds no rootfs (run install first)" >&2; exit 1; }
    install -m 755 -o root -g root build/ofono/ofonod /target/usr/local/sbin/ofonod
    install -d -o root -g root /target/etc/systemd/system/ofono.service.d
    # stderr goes to the journal: Debian's unit drops it, and with it the reason of an abort.
    printf '%s\n' '[Service]' 'ExecStart=' 'ExecStart=/usr/local/sbin/ofonod -n' 'StandardError=journal' \
        >/target/etc/systemd/system/ofono.service.d/n9.conf
    echo "ofono: $(sha256sum /target/usr/local/sbin/ofonod)"
    exit 0
fi

if [ "$STEP" = inner-callaudio ]; then
    [ -x /target/sbin/init ] || { echo "$NFSROOT holds no rootfs (run install first)" >&2; exit 1; }
    install -D -m 755 -o root -g root build/callaudio/n9-callpipe /target/usr/local/libexec/n9-callpipe
    install -m 755 -o root -g root rootfs/callaudio/callaudio.py /target/usr/local/sbin/n9-callaudio
    install -m 644 -o root -g root rootfs/callaudio/n9-callaudio.service /target/etc/systemd/system/
    for r in etc/udev/rules.d/73-n9-cmt-speech.rules usr/share/alsa/ucm2/conf.d/n9-twl5031/HiFi.conf \
        etc/wireplumber/wireplumber.conf.d/81-n9-audio.conf \
        etc/wireplumber/wireplumber.conf.d/82-n9-earpiece.conf \
        usr/local/share/wireplumber/scripts/n9-earpiece.lua; do
        install -D -m 644 -o root -g root "rootfs/overlay/$r" "/target/$r"
    done
    # Starts with oFono, which stays off at boot.
    chroot /target systemctl enable n9-callaudio.service
    echo "callaudio: $(sha256sum /target/usr/local/libexec/n9-callpipe)"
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
         else echo "WARNING: no $FWTAR: no Bluetooth firmware (FWTAR=... $0 firmware)" >&2; fi
         if [ -s build/ofono/ofonod ]; then "$0" ofono
         else echo "WARNING: no build/ofono/ofonod: Debian's oFono resets the modem (scripts/build-ofono.sh, $0 ofono)" >&2; fi
         if [ -s build/callaudio/n9-callpipe ]; then "$0" callaudio
         else echo "WARNING: no build/callaudio/n9-callpipe: calls stay silent (scripts/build-callaudio.sh, $0 callaudio)" >&2; fi ;;
firmware) [ -s "$FWTAR" ] || { echo "$FWTAR missing (set FWTAR)" >&2; exit 1; }
         [ -d "$NFSROOT" ] || { echo "$NFSROOT missing: run sudo host/n9-nfs-setup.sh" >&2; exit 1; }
         in_root_container -v "$NFSROOT:/target" n9-build env NFSROOT="$NFSROOT" FWTAR="$FWTAR" scripts/build-rootfs.sh inner-firmware
         if [ -s "$NVS" ]; then
             in_root_container -v "$NFSROOT:/target" n9-build env NFSROOT="$NFSROOT" scripts/build-rootfs.sh inner-nvs
         else echo "WARNING: no $NVS: no Wi-Fi calibration (scripts/wifi-nvs.py CAL_DUMP $NVS)" >&2; fi ;;
packages) [ -d "$NFSROOT" ] || { echo "$NFSROOT missing: run sudo host/n9-nfs-setup.sh" >&2; exit 1; }
         in_root_container -v "$NFSROOT:/target" n9-build env NFSROOT="$NFSROOT" scripts/build-rootfs.sh inner-packages ;;
ofono)   [ -s build/ofono/ofonod ] || { echo "no build/ofono/ofonod (run scripts/build-ofono.sh)" >&2; exit 1; }
         in_root_container -v "$NFSROOT:/target" n9-build env NFSROOT="$NFSROOT" scripts/build-rootfs.sh inner-ofono ;;
callaudio) [ -s build/callaudio/n9-callpipe ] || { echo "no build/callaudio/n9-callpipe (run scripts/build-callaudio.sh)" >&2; exit 1; }
         in_root_container -v "$NFSROOT:/target" n9-build env NFSROOT="$NFSROOT" scripts/build-rootfs.sh inner-callaudio ;;
desktop) [ -d "$NFSROOT" ] || { echo "$NFSROOT missing: run sudo host/n9-nfs-setup.sh" >&2; exit 1; }
         if [ ! -e "$BEFORE" ]; then
             # tar's exit status is lost in the pipe, so it reports success through a file.
             rm -f "$BEFORE.ok"
             umask 077   # it holds the phone's SSH host keys
             { in_root_container -v "$NFSROOT:/target:ro" n9-build tar -C /target --numeric-owner -cpf - . && : >"$BEFORE.ok"; } |
                 zstd -q -T0 -f -o "$BEFORE.tmp"
             [ -e "$BEFORE.ok" ] || { echo "archiving $NFSROOT failed" >&2; exit 1; }
             rm -f "$BEFORE.ok"; mv "$BEFORE.tmp" "$BEFORE"
         fi
         in_root_container -v "$NFSROOT:/target" n9-build env NFSROOT="$NFSROOT" scripts/build-rootfs.sh inner-desktop ;;
all)     "$0" build && "$0" install ;;
modules) [ -d build/modules/lib/modules ] || { echo "no build/modules (run scripts/dev.sh scripts/build-kernel.sh)" >&2; exit 1; }
         in_root_container -v "$NFSROOT:/target" n9-build env NFSROOT="$NFSROOT" scripts/build-rootfs.sh inner-modules ;;
*)       echo "usage: $0 [build|install|modules|firmware|packages|ofono|callaudio|desktop|all]" >&2; exit 1 ;;
esac
