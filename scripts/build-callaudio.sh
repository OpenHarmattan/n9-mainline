#!/bin/sh
# Build n9-callpipe (rootfs/callaudio) with Nokia's libcmtspeechdata for the N9 ->
# build/callaudio/n9-callpipe (armhf). Runs the host tests first. Leaves the patched library source
# in build/callaudio/src, for make -C scripts/callaudio-host test. Needs Docker and network.
set -eu
cd "$(dirname "$0")/.."
if [ "${1:-}" != inner ]; then
    mkdir -p build/callaudio
    docker build -q -t n9-callaudio - <docker/callaudio.Dockerfile >/dev/null
    exec docker run --rm -u "$(id -u):$(id -g)" -v "$PWD:/work:ro" -v "$PWD/build/callaudio:/out" n9-callaudio \
        /work/scripts/build-callaudio.sh inner
fi
COMMIT=fcc1df71ff3747c34b0a00d6a552b334dfd41906
rm -rf /out/src /out/host /out/inc
git clone -q https://gitlab.com/libcmtspeechdata/libcmtspeechdata.git /out/src
git -C /out/src checkout -q --detach $COMMIT
[ "$(git -C /out/src rev-parse HEAD)" = $COMMIT ] || { echo "libcmtspeechdata is not at $COMMIT" >&2; exit 1; }
for p in /work/rootfs/callaudio/cmtspeech-*.patch; do echo "patch: ${p##*/}"; patch -s -d /out/src -p1 <"$p"; done
make -s -C /work/scripts/callaudio-host OUT=/out/host CMT=/out/src test 2>/dev/null

# The library asks for the kernel's header by its old name.
mkdir -p /out/inc/linux
cp /work/external/linux/include/uapi/linux/hsi/cs-protocol.h /out/inc/linux/cs-protocol.h
CC=arm-linux-gnueabihf-gcc
CFLAGS="-std=gnu11 -O2 -I/work/rootfs/callaudio -I/out/src -I/out/inc -DHAVE_LINUX_CS_PROTOCOL_H=1"
export PKG_CONFIG_LIBDIR=/usr/lib/arm-linux-gnueabihf/pkgconfig
PW_CFLAGS=$(pkg-config --cflags libpipewire-0.3 | sed 's/-I/-isystem /g')
PW_LIBS=$(pkg-config --libs libpipewire-0.3)
OBJ=$(mktemp -d)
cd "$OBJ"
# shellcheck disable=SC2086
for f in cmtspeech_nokiamodem cmtspeech_msgs cmtspeech_backend_common sal_debug; do $CC $CFLAGS -w -c "/out/src/$f.c"; done
# shellcheck disable=SC2086
for f in callpipe framebuf link micgain ramp; do $CC $CFLAGS $PW_CFLAGS -Wall -Wextra -c "/work/rootfs/callaudio/$f.c"; done
# shellcheck disable=SC2086
$CC -s -o /out/n9-callpipe ./*.o $PW_LIBS -lm
file /out/n9-callpipe
