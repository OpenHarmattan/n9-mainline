#!/bin/sh
# Build zsavajji's 6.18 kernel (external/linux_mainline_rm696) with our rescue initramfs, to compare
# against -> build/reference/zImage-n9-reference. Storage and charging drivers are off.
# Run inside the container, after scripts/build-initramfs.sh: scripts/dev.sh scripts/build-reference.sh
set -eu

src=/work/external/linux_mainline_rm696
out=/work/build/reference/kernel
mkdir -p "$out"

make -s -C "$src" O="$out" ARCH=arm CROSS_COMPILE=arm-linux-gnueabihf- omap2plus_defconfig
"$src/scripts/kconfig/merge_config.sh" -m -O "$out" "$out/.config" "$src/arch/arm/configs/rm696.config" >/dev/null
"$src/scripts/config" --file "$out/.config" \
    --set-str LOCALVERSION -n9-reference \
    --set-str INITRAMFS_SOURCE '/work/build/initramfs /work/build/initramfs.list' \
    --set-val INITRAMFS_ROOT_UID "$(id -u)" --set-val INITRAMFS_ROOT_GID "$(id -g)" \
    --enable BLK_DEV_INITRD --enable DEVTMPFS --enable DEVTMPFS_MOUNT \
    --enable CONFIGFS_FS --enable PSTORE_COMPRESS \
    --set-str EXTRA_FIRMWARE '' \
    --disable SECURITY_AEGIS --disable MMC_BLOCK --disable MTD \
    --disable CHARGER_TWL5031_BCC --disable CHARGER_TWL4030 \
    --disable CMDLINE_EXTEND --enable CMDLINE_FORCE --set-str CMDLINE 'root=/dev/ram0 rdinit=/init console=tty0 loglevel=7 printk.devkmsg=on panic=10 omap_wdt.early_enable=1'
make -s -C "$src" O="$out" ARCH=arm CROSS_COMPILE=arm-linux-gnueabihf- olddefconfig

for option in ARM_APPENDED_DTB ARM_ATAG_DTB_COMPAT CMDLINE_FORCE BLK_DEV_INITRD DEVTMPFS USB_MUSB_GADGET USB_MUSB_OMAP2PLUS TWL4030_USB USB_CONFIGFS_ECM CONFIGFS_FS PSTORE_RAM; do
    grep -qx "CONFIG_${option}=y" "$out/.config" || { echo "Missing CONFIG_$option" >&2; exit 1; }
done
if grep -E '^CONFIG_(MTD|MMC_BLOCK|CHARGER_TWL5031_BCC|CHARGER_TWL4030)=[ym]' "$out/.config"; then
    echo 'Storage or charging driver enabled' >&2
    exit 1
fi

make -s -C "$src" O="$out" ARCH=arm CROSS_COMPILE=arm-linux-gnueabihf- -j"$(nproc)" zImage ti/omap/omap3-n9.dtb
cat "$out/arch/arm/boot/zImage" "$out/arch/arm/boot/dts/ti/omap/omap3-n9.dtb" > /work/build/reference/zImage-n9-reference
sha256sum /work/build/reference/zImage-n9-reference
