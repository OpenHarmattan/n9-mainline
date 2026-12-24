#!/bin/sh
# Build Debian's oFono 2.16-5 with rootfs/ofono-patches for the N9 -> build/ofono/ofonod (armhf).
# Only the daemon: the rest of the installed ofono package stays as it is. Needs Docker and network.
set -eu
cd "$(dirname "$0")/.."
if [ "${1:-}" != inner ]; then
    mkdir -p build/ofono
    exec docker run --rm -v "$PWD:/work:ro" -v "$PWD/build/ofono:/out" debian:trixie \
        /work/scripts/build-ofono.sh inner "$(id -u):$(id -g)"
fi
V=2.16 POOL=http://deb.debian.org/debian/pool/main/o/ofono
dpkg --add-architecture armhf
apt-get -qq update
DEBIAN_FRONTEND=noninteractive apt-get -qq install -y --no-install-recommends curl ca-certificates xz-utils \
    make patch pkg-config gcc-arm-linux-gnueabihf libc6-dev-armhf-cross libglib2.0-dev:armhf libdbus-1-dev:armhf \
    libudev-dev:armhf libbluetooth-dev:armhf systemd-dev >/dev/null
mkdir /src && cd /src
curl -sSfLO $POOL/ofono_$V.orig.tar.xz
curl -sSfLO $POOL/ofono_$V-5.debian.tar.xz
sha256sum -c <<S
6fa2e168e74e1d1879008806537eff2f0b3c86eb5412fbc093f4236e2a15c9ef  ofono_$V.orig.tar.xz
3ab28ac27c120c3c500c28e0392ec19ae1238973265bef08990494d515c43dbe  ofono_$V-5.debian.tar.xz
S
tar xf ofono_$V.orig.tar.xz && cd ofono-$V && tar xf ../ofono_$V-5.debian.tar.xz
for p in $(grep -v '^#' debian/patches/series); do patch -s -p1 <"debian/patches/$p"; done
for p in /work/rootfs/ofono-patches/*.patch; do echo "patch: ${p##*/}"; patch -s -p1 <"$p"; done
export PKG_CONFIG_LIBDIR=/usr/lib/arm-linux-gnueabihf/pkgconfig:/usr/share/pkgconfig
./configure --host=arm-linux-gnueabihf --prefix=/usr --sysconfdir=/etc --localstatedir=/var --libdir=/usr/lib \
    --enable-bluetooth --enable-dundee --with-systemdunitdir=/usr/lib/systemd/system >/out/configure.log 2>&1
# Everything, as only the default target makes the generated headers first.
make -j"$(($(nproc) / 2 + 1))" >/out/make.log 2>&1 || { tail -30 /out/make.log; exit 1; }
arm-linux-gnueabihf-strip -o /out/ofonod src/ofonod
chown -R "$2" /out
ls -l /out/ofonod
