#!/bin/sh
# Phase 0.3: read-only full backup of the N9 under Harmattan.
# Dumps all OneNAND partitions (nanddump), the eMMC p2/p3 images and the p1 image
# (p1 is the MyDocs FAT32 partition; devel-su on Harmattan has no CAP_SYS_ADMIN so
# it cannot be mounted read-only and tarred on the phone), plus metadata and checksums.
#
# Usage: scripts/backup-phone.sh [user@host]   (default user@192.168.2.15)
# Env (same as phone-survey.sh):
#   SSH_CONFIG         ssh -F config (legacy algorithms for Harmattan OpenSSH 5.1)
#   SSH_ASKPASS etc.   standard OpenSSH env for the login password
#   DEVEL_SU_PASSWORD  password for devel-su
#   BACKUP_DIR         output directory (default backups/n9-<timestamp>)
set -eu
TARGET=${1:-user@192.168.2.15}
OUT=${BACKUP_DIR:-backups/n9-$(date +%Y%m%d-%H%M%S)}
: "${DEVEL_SU_PASSWORD:?set DEVEL_SU_PASSWORD}"

quote() { printf "'%s'" "$(printf '%s' "$1" | sed "s/'/'\\\\''/g")"; }

ssh_do() {
    if [ -n "${SSH_CONFIG:-}" ]; then
        ssh -F "$SSH_CONFIG" -o ConnectTimeout=10 "$TARGET" "$1"
    else
        ssh -o ConnectTimeout=10 "$TARGET" "$1"
    fi
}

# Run a command as root remotely and emit its stdout on the local stdout.
# devel-su prints "Password: \n" (11 bytes) on stdout before the child's output;
# strip it remotely so binary streams stay clean. stderr is left alone.
remote_root() {
    q=$(quote "$1")
    printf '%s\n' "$DEVEL_SU_PASSWORD" |
        ssh_do "PATH=/sbin:/usr/sbin:/bin:/usr/bin devel-su -c $q | tail -c +12"
}

mkdir -p "$OUT/onenand" "$OUT/emmc" "$OUT/meta"

echo ">> metadata"
ssh_do 'id; uname -a; cat /proc/cmdline; cat /proc/mtd; cat /proc/partitions; cat /etc/fstab' \
    >"$OUT/meta/system.txt"
remote_root 'sfdisk -l /dev/mmcblk0' >"$OUT/meta/sfdisk.txt"

# All OneNAND partitions (mtd0..mtd5; mtd6 is the whole-chip aggregate, covered by these).
for spec in "mtd0 bootloader" "mtd1 config" "mtd2 kernel" \
            "mtd3 log" "mtd4 var" "mtd5 moslo"; do
    dev=${spec%% *}
    name=${spec#* }
    echo ">> onenand/$dev-$name"
    remote_root "nanddump -q -a /dev/$dev" \
        >"$OUT/onenand/$dev-$name.nanddump" \
        2>"$OUT/onenand/$dev-$name.stderr"
done

# eMMC partitions p1 (MyDocs/content), p2 (rootfs), p3.
for p in 1 2 3; do
    echo ">> emmc/mmcblk0p$p"
    remote_root "dd if=/dev/mmcblk0p$p bs=1M" \
        >"$OUT/emmc/mmcblk0p$p.img" \
        2>"$OUT/emmc/mmcblk0p$p.stderr"
done

echo ">> checksums"
(cd "$OUT" && find . -type f ! -name SHA256SUMS -print0 |
    sort -z | xargs -0 sha256sum >SHA256SUMS)

echo "Saved to $OUT"
