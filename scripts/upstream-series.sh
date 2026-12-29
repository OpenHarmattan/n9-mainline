#!/bin/sh
# upstream-series.sh: rebuild the Bluetooth and serial upstream series in kernel/upstream/
# from external/linux. Nothing is sent.
# Usage: scripts/upstream-series.sh [BRANCH]   (default: the branch checked out in external/linux)
#
# Branches upstream-bt / upstream-serial are reset to the tag in kernel/BASE in the worktree
# build/upstream-wt (created if missing) and get the patches by subject: core first
# (hci_sync, MGMT), then hci_nokia in its tested order. The Bluetooth cover letter is
# kernel/upstream/bluetooth-cover.txt (first paragraph = subject). Each series is
# then checked with git am on the clean base. The owner adds Signed-off-by (git am -s /
# format-patch -s).
set -eu
cd "$(dirname "$0")/.."
ROOT=$PWD K=$ROOT/external/linux W=$ROOT/build/upstream-wt U=$ROOT/kernel/upstream BASE=$(cat kernel/BASE)
N=${1:-$(git -C "$K" symbolic-ref --short HEAD)}

[ -d "$W" ] || git -C "$K" worktree add -q --detach "$W" "$BASE"
git -C "$K" config branch.upstream-bt.description "$(cat "$U/bluetooth-cover.txt")"

pick() { # branch subjects...
    b=$1; shift
    git -C "$W" switch -q -C "$b" "$BASE"
    for s in "$@"; do
        c=$(git -C "$K" log "$N" --format=%h -1 -F --grep="$s" "$BASE..$N")
        [ -n "$c" ] || { echo "not on $N: $s" >&2; exit 1; }
        git -C "$W" cherry-pick "$c" >/dev/null
        echo "$b: $c $s"
    done
}
pick upstream-bt \
    "Bluetooth: hci_sync: Don't fail init on broken LE Read Supported States" \
    "Bluetooth: MGMT: Pair an LE link only once L2CAP is set up" \
    "Bluetooth: hci_nokia: Load the TI1273 firmware by chip version" \
    "Bluetooth: hci_nokia: Mark the TI1273 LE firmware's LE states as broken" \
    "Bluetooth: hci_nokia: Toggle only RTS on runtime suspend and resume" \
    "Bluetooth: hci_nokia: Bound the wait for the UART to drain" \
    "Bluetooth: hci_nokia: Recover from a controller that stopped answering" \
    "Bluetooth: hci_nokia: Check a silent controller with a command" \
    "Bluetooth: hci_nokia: Don't lower RTS while the chip wakes the host" \
    "Bluetooth: hci_nokia: Suspend the UART only after 100 ms of quiet"
pick upstream-serial "serial: 8250_omap: Raise RTS only after enabling autoRTS"
git -C "$W" diff --quiet "$N" upstream-bt -- drivers/bluetooth net/bluetooth ||
    { echo "upstream-bt differs from $N in Bluetooth files" >&2; exit 1; }
git -C "$W" diff --quiet "$N" upstream-serial -- drivers/tty ||
    { echo "upstream-serial differs from $N in drivers/tty" >&2; exit 1; }

rm -rf "$U/bluetooth" "$U/serial"; mkdir -p "$U/bluetooth" "$U/serial"
git -C "$W" format-patch -q --no-signature --base="$BASE" --cover-letter \
    --cover-from-description=subject --to=linux-bluetooth@vger.kernel.org \
    --cc='Marcel Holtmann <marcel@holtmann.org>' \
    --cc='Luiz Augusto von Dentz <luiz.dentz@gmail.com>' \
    -o "$U/bluetooth" "$BASE"..upstream-bt
git -C "$W" format-patch -q --no-signature --base="$BASE" \
    --to='Greg Kroah-Hartman <gregkh@linuxfoundation.org>' --to='Jiri Slaby <jirislaby@kernel.org>' \
    --cc=linux-serial@vger.kernel.org --cc=linux-kernel@vger.kernel.org \
    --cc=linux-omap@vger.kernel.org -o "$U/serial" "$BASE"..upstream-serial

for s in bluetooth:upstream-bt serial:upstream-serial; do
    d=${s%%:*} b=${s#*:}
    git -C "$W" switch -q --detach "$BASE"
    # shellcheck disable=SC2046
    git -C "$W" am -q $(ls "$U/$d"/*.patch | grep -v 0000-cover-letter)
    git -C "$W" diff --quiet HEAD "$b" || { echo "git am of $d differs from $b" >&2; exit 1; }
    echo "git am $d: ok"
done
git -C "$W" switch -q upstream-bt
ls "$U"/bluetooth "$U"/serial
