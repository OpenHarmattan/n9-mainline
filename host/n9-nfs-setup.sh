#!/bin/sh
# Host side of the N9's NFS root (Phase 1b). Run once, as root: sudo host/n9-nfs-setup.sh
# Creates /srv/n9-rootfs, exports it read-write to the phone's USB address only, and starts
# nfs-server (NFSv4 over TCP 2049: no rpcbind or mountd needed by the phone). Also installs
# the NM dispatcher that lets the phone's NAT through Docker's FORWARD DROP, and applies it now.
# Safe to re-run.
# Undo: rm /etc/exports.d/n9.exports /etc/NetworkManager/dispatcher.d/90-n9-docker-forward;
#       exportfs -ra; systemctl disable --now nfs-server
set -eu
cd "$(dirname "$0")"
[ "$(id -u)" = 0 ] || { echo "run as root (sudo)" >&2; exit 1; }
install -d -m 755 /srv/n9-rootfs
install -d /etc/exports.d
cat >/etc/exports.d/n9.exports <<'EOF'
# Nokia N9 Debian root over USB ECM (n9-mainline, host/n9-nfs-setup.sh)
/srv/n9-rootfs 192.168.2.15(rw,sync,no_root_squash,no_subtree_check,insecure)
EOF
systemctl enable --now nfs-server
exportfs -ra
exportfs -v | grep n9-rootfs
install -m 755 90-n9-docker-forward /etc/NetworkManager/dispatcher.d/90-n9-docker-forward
IF=$(nmcli -g GENERAL.DEVICES connection show --active n9-usb 2>/dev/null || true)
if [ -n "$IF" ]; then
    CONNECTION_ID=n9-usb /etc/NetworkManager/dispatcher.d/90-n9-docker-forward "$IF" up
    iptables -S DOCKER-USER
fi
