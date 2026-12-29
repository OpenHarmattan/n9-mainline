#!/bin/sh
# Back up the N9 under Harmattan, reading only: all OneNAND partitions (nanddump, with OOB data), the
# eMMC partitions p1 (MyDocs), p2 (root) and p3 as raw images, and the stock firmware files.
# Usage: DEVEL_SU_PASSWORD=... scripts/backup-phone.sh [user@host]   (default user@192.168.2.15)
#   DEVEL_SU_PASSWORD  password for devel-su
#   BACKUP_DIR         output directory (default backups/n9-<timestamp>), must not exist
#   PARTITIONS         eMMC partitions to copy (default "1 2 3"; "2 3" leaves out MyDocs, about 9 GB)
#   SSH_CONFIG         ssh -F config (default host/harmattan-ssh.conf)
#   SSH_ASKPASS etc.   standard OpenSSH env for the login password
# Every read must report success and have exactly the size the phone gives for the partition. If not,
# the script stops with an error and leaves out SHA256SUMS: such a backup is not complete.
# The root file system is in use while it is copied: its image needs a journal replay (e2fsck on a copy).
set -eu
umask 077
cd "$(dirname "$0")/.."
TARGET=${1:-user@192.168.2.15}
OUT=${BACKUP_DIR:-backups/n9-$(date +%Y%m%d-%H%M%S)}
SSH_CONFIG=${SSH_CONFIG:-host/harmattan-ssh.conf}
: "${DEVEL_SU_PASSWORD:?set DEVEL_SU_PASSWORD}"
[ ! -e "$OUT" ] || { echo "$OUT exists" >&2; exit 1; }

die() { echo "BACKUP FAILED: $*" >&2; echo "$OUT is incomplete, do not rely on it" >&2; exit 1; }
quote() { printf "'%s'" "$(printf '%s' "$1" | sed "s/'/'\\\\''/g")"; }
ssh_do() { ssh -F "$SSH_CONFIG" -o ConnectTimeout=10 "$TARGET" "$1"; }

# read_root FILE COMMAND [SIZE]: run COMMAND as root on the phone, its output into FILE.
# devel-su prints "Password: \n" (11 bytes) on stdout before the output; tail strips it on the phone, so
# binary data stays clean. The pipe hides COMMAND's exit status: it comes back on stderr instead.
read_root() {
    q=$(quote "$2; echo N9_STATUS=\$? >&2")
    printf '%s\n' "$DEVEL_SU_PASSWORD" |
        ssh_do "PATH=/sbin:/usr/sbin:/bin:/usr/bin devel-su -c $q | tail -c +12" \
        >"$1" 2>"$1.stderr" || die "$1: connection lost"
    grep -q 'N9_STATUS=0$' "$1.stderr" || die "$1: read error, see $1.stderr"
    [ -z "${3:-}" ] || [ "$(stat -c %s "$1")" = "$3" ] ||
        die "$1: $(stat -c %s "$1") bytes, expected $3"
}

mkdir -p build/reference "$OUT/onenand" "$OUT/emmc" "$OUT/meta"

echo ">> metadata"
SYS=$OUT/meta/system.txt
ssh_do 'id; uname -a; cat /proc/cmdline; cat /proc/mtd; cat /proc/partitions; cat /etc/fstab' >"$SYS" ||
    die "cannot read the phone's data"
read_root "$OUT/meta/sfdisk.txt" 'sfdisk -l /dev/mmcblk0'

# mtd0..mtd5; mtd6 is the whole chip, covered by these. nanddump adds 128 bytes of OOB per 4096.
for spec in "mtd0 bootloader" "mtd1 config" "mtd2 kernel" "mtd3 log" "mtd4 var" "mtd5 moslo"; do
    dev=${spec%% *} name=${spec#* }
    hex=$(awk -v d="$dev:" -v n="\"$name\"" '$1 == d && $4 == n { print $2 }' "$SYS")
    [ -n "$hex" ] || die "no $dev \"$name\" on this phone, see $SYS"
    echo ">> onenand/$dev-$name"
    read_root "$OUT/onenand/$dev-$name.nanddump" "nanddump -q -a /dev/$dev" $((0x$hex / 4096 * 4224))
done

for p in ${PARTITIONS:-1 2 3}; do
    kib=$(awk -v d="mmcblk0p$p" '$4 == d { print $3 }' "$SYS")
    [ -n "$kib" ] || die "no mmcblk0p$p on this phone, see $SYS"
    echo ">> emmc/mmcblk0p$p ($((kib / 1024)) MiB)"
    read_root "$OUT/emmc/mmcblk0p$p.img" "dd if=/dev/mmcblk0p$p bs=1M" $((kib * 1024))
done

echo ">> firmware"
read_root "$OUT/firmware-stock.tar.gz" 'tar -C / -czf - lib/firmware usr/share/mxt-config'
tar -tzf "$OUT/firmware-stock.tar.gz" >/dev/null || die "firmware-stock.tar.gz is damaged"

echo ">> checksums"
(cd "$OUT" && find . -type f ! -name 'SHA256SUMS*' -print0 | sort -z | xargs -0 sha256sum >SHA256SUMS.tmp &&
    mv SHA256SUMS.tmp SHA256SUMS)
echo "Backup complete, all sizes match: $OUT"
echo "Keep a copy on another disk, and keep it private."
