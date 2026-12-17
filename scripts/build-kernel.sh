#!/bin/sh
# Build the N9 kernel (run inside the container: scripts/dev.sh scripts/build-kernel.sh).
# omap2plus_defconfig + kernel/n9.config, out of tree in build/kernel. Output:
#   build/zImage-n9 = zImage with omap3-n9.dtb appended (NOLO passes ATAGs, no DTB).
# Rebuilds the initramfs first, since it is built into the image.
set -eu
cd "$(dirname "$0")/.."
SRC=/work/external/linux
O=/work/build/kernel
J=$(nproc)
scripts/build-initramfs.sh
mkdir -p "$O"
make -C "$SRC" O="$O" -s omap2plus_defconfig
printf 'CONFIG_INITRAMFS_ROOT_UID=%s\nCONFIG_INITRAMFS_ROOT_GID=%s\n' "$(id -u)" "$(id -g)" >"$O/uid.config"
"$SRC/scripts/kconfig/merge_config.sh" -m -O "$O" "$O/.config" kernel/n9.config "$O/uid.config" >/dev/null
make -C "$SRC" O="$O" -s olddefconfig
scripts/check-config.sh "$O/.config"
make -C "$SRC" O="$O" -j"$J" zImage modules ti/omap/omap3-n9.dtb
# Modules for the Debian rootfs (scripts/build-rootfs.sh copies them in).
rm -rf build/modules
make -C "$SRC" O="$O" -s INSTALL_MOD_PATH=/work/build/modules INSTALL_MOD_STRIP=1 modules_install
cat "$O/arch/arm/boot/zImage" "$O/arch/arm/boot/dts/ti/omap/omap3-n9.dtb" >build/zImage-n9
echo "build/zImage-n9: $(stat -c %s build/zImage-n9) bytes, $(cat "$O/include/config/kernel.release")"
# Rescue variant: the same kernel with n9.nfsroot= dropped from the built-in cmdline, so the
# initramfs stays in the rescue system (display debugging without the NFS root). Its own build
# tree, so the main one stays incremental; the modules are the same (vermagic ignores CMDLINE).
if [ "${RESCUE:-1}" = 1 ]; then
    R=/work/build/kernel-rescue
    mkdir -p "$R"
    cp "$O/.config" "$R/.config"
    sed -i 's/ n9\.nfsroot=[^" ]*//' "$R/.config"
    grep -q 'n9\.nfsroot=' "$R/.config" && { echo "rescue: n9.nfsroot= still in .config" >&2; exit 1; }
    make -C "$SRC" O="$R" -s olddefconfig
    make -C "$SRC" O="$R" -j"$J" zImage ti/omap/omap3-n9.dtb
    cat "$R/arch/arm/boot/zImage" "$R/arch/arm/boot/dts/ti/omap/omap3-n9.dtb" >build/zImage-n9-rescue
    echo "build/zImage-n9-rescue: $(stat -c %s build/zImage-n9-rescue) bytes ($(grep '^CONFIG_CMDLINE=' "$R/.config"))"
fi
