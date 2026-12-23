#!/bin/bash
# Run from the project root: run.sh LABEL VERSION /IVT-PATH INDEX|l [x] [MICROSECONDS], or
# run.sh LABEL VERSION DURATION_MS MAGNITUDE PERIOD_MS. VERSION is 50462727 (0x03020007, as stock).
# One stock immvibed session on the host against the recording shim, no network or devices.
cd "${VIBRA_DIR:-build/feedback-v42/host-emu}"; l=log/$1; shift; mkdir -p "$l"; rm -f "$l"/*
exec bwrap --unshare-all --die-with-parent --new-session --ro-bind root / --dev /dev --proc /proc --tmpfs /tmp --tmpfs /var --dir /var/run/immvibed --bind "$l" /log \
 --tmpfs /host --ro-bind /usr/bin/bash /host/bash --ro-bind /usr/lib /host/lib --ro-bind /usr/bin/sleep /host/sleep --clearenv --setenv LD_BIND_NOW 1 \
 /host/lib/ld-linux-x86-64.so.2 --library-path /host/lib /host/bash -c '
 LD_PRELOAD= ; S="/host/lib/ld-linux-x86-64.so.2 --library-path /host/lib /host/sleep"
 (export LD_PRELOAD=/usr/lib/libsysinfo.so.0; exec /usr/sbin/immvibed --no-fork) >/log/daemon.txt 2>&1 & p=$!
 $S 1; /usr/bin/client "$@" >/log/client.txt 2>&1; echo "client exit $?" >>/log/client.txt; kill $p' x "$@"
