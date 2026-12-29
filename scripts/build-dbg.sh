#!/bin/sh
# Debug variant of the current kernel: oopses and hangs panic, and an L3 error dumps the SDMA channels
# (kernel/debug/l3-sdma-dump.patch, applied to external/linux only during the build).
# Run inside the container, after scripts/build-kernel.sh: scripts/dev.sh env TAG=v50 scripts/build-dbg.sh
#   -> build/zImage-n9-$TAG-dbg (default TAG: dev) and build/modules-dbg. Own tree: build/kernel-dbg.
set -eu
cd /work
SRC=/work/external/linux
O=/work/build/kernel-dbg
mkdir -p "$O"
# DEBUG only: dump SDMA channels on an L3 error (the OBEX-push crash); never in the branch
git -C "$SRC" apply /work/kernel/debug/l3-sdma-dump.patch
trap 'git -C "$SRC" apply -R /work/kernel/debug/l3-sdma-dump.patch' EXIT
cp build/kernel/.config "$O/.config"
cat >"$O/dbg.config" <<'C'
CONFIG_LOCALVERSION="-n9-dbg"
CONFIG_PANIC_ON_OOPS=y
CONFIG_SOFTLOCKUP_DETECTOR=y
CONFIG_BOOTPARAM_SOFTLOCKUP_PANIC=1
CONFIG_DETECT_HUNG_TASK=y
CONFIG_DEFAULT_HUNG_TASK_TIMEOUT=60
CONFIG_WQ_WATCHDOG=y
CONFIG_DEBUG_LIST=y
CONFIG_SCHED_STACK_END_CHECK=y
C
"$SRC/scripts/kconfig/merge_config.sh" -m -O "$O" "$O/.config" "$O/dbg.config" >/dev/null
make -C "$SRC" O="$O" -s olddefconfig
grep -E 'LOCALVERSION=|PANIC_ON_OOPS|SOFTLOCKUP|HUNG_TASK|WQ_WATCHDOG|DEBUG_LIST=|STACK_END' "$O/.config"
make -C "$SRC" O="$O" -j"$(nproc)" zImage modules ti/omap/omap3-n9.dtb
rm -rf build/modules-dbg
make -C "$SRC" O="$O" -s INSTALL_MOD_PATH=/work/build/modules-dbg INSTALL_MOD_STRIP=1 modules_install
cat "$O/arch/arm/boot/zImage" "$O/arch/arm/boot/dts/ti/omap/omap3-n9.dtb" >build/zImage-n9-${TAG:-dev}-dbg
echo "build/zImage-n9-${TAG:-dev}-dbg: $(stat -c %s build/zImage-n9-${TAG:-dev}-dbg) bytes, $(cat "$O/include/config/kernel.release")"
