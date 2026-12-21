#!/bin/sh
# Load the N9 audio modules on the rescue image (v38+) and check that both cards probe.
# Usage: scripts/audio-rescue-load.sh
#   Boot build/zImage-n9-v40-rescue first and wait for SSH. The rescue initramfs has no modules
#   and no modprobe database, so this copies the built modules to the phone's /tmp in dependency
#   order and insmods them. It fails unless both ALSA cards appear and the speaker amplifier
#   enable pin (TWL GPIO 7) is driven low.
# shellcheck disable=SC2016  # single-quoted commands are meant to expand on the phone
set -eu
cd "$(dirname "$0")/.."

SSH="ssh -o UserKnownHostsFile=build/reference/known_hosts -o HostKeyAlias=n9-rescue -o ConnectTimeout=5 root@192.168.2.15"
ph() { $SSH "$@"; }

$SSH true || { echo "no SSH to the rescue image on the phone (boot build/zImage-n9-v40-rescue first)" >&2; exit 1; }
if ph 'grep -q "n9.nfsroot=" /proc/cmdline'; then
    echo "this is the Debian image, not rescue: audio modules are already loaded by udev" >&2
    exit 1
fi
REL=$(ls build/modules/lib/modules)
[ "$(ph uname -r)" = "$REL" ] || { echo "phone runs $(ph uname -r), build/modules is $REL" >&2; exit 1; }

# Order matters: ASoC core, McBSP/SDMA, codecs and amplifier, then the machine drivers.
# snd-soc-omap-mcbsp is not a modprobe dependency of either machine driver, but both cards
# need its DAI and clock parent, so it must be loaded explicitly.
REQUESTED="snd-soc-omap-mcbsp snd-soc-twl4030 snd-soc-simple-amplifier \
snd-soc-tlv320dac33 snd-soc-tpa6130a2 snd-soc-omap-twl4030 snd-soc-nokia-n9"
MODBASE=$(cd "build/modules/lib/modules/$REL" && pwd)
FILES=$(
    for m in $REQUESTED; do
        modprobe -d build/modules -S "$REL" --show-depends "$m" |
            awk '$1 == "insmod" { print $2 }'
    done | sed "s#^$MODBASE/##" | awk '!seen[$0]++'
)
echo "modules ($REL):"
echo "$FILES" | sed 's/^/  /'

ph 'rm -rf /tmp/n9-audio-modules; mkdir -p /tmp/n9-audio-modules'
# shellcheck disable=SC2086  # one path per line, no spaces in module names
tar -C "$MODBASE" -cf - $FILES | ph 'tar -C /tmp/n9-audio-modules -xf -'

echo "$FILES" | while IFS= read -r f; do
    [ -n "$f" ] || continue
    echo "insmod $f"
    $SSH "insmod '/tmp/n9-audio-modules/$f'" </dev/null
done

i=0
while [ $i -lt 10 ]; do
    CARDS=$(ph 'cat /proc/asound/cards')
    case "$CARDS" in
        *n9-dac33*)
            case "$CARDS" in *n9-twl5031*) break ;; esac ;;
    esac
    sleep 1
    i=$((i + 1))
done
echo "$CARDS"
case "$CARDS" in
    *n9-dac33*) ;;
    *) echo "missing n9-dac33 in /proc/asound/cards" >&2; exit 1 ;;
esac
case "$CARDS" in
    *n9-twl5031*) ;;
    *) echo "missing n9-twl5031 in /proc/asound/cards" >&2; exit 1 ;;
esac

# The rescue rcS mounts debugfs already; its busybox has no mountpoint applet.
ph '[ -e /sys/kernel/debug/gpio ] || mount -t debugfs none /sys/kernel/debug'
PIN=$(ph 'awk "/^gpiochip/ {twl = /twl4030/} twl && index(\$0, \"|enable\") {print}" /sys/kernel/debug/gpio')
echo "speaker amplifier enable: ${PIN:-not found}"
case "$PIN" in
    *"out lo"*) ;;
    *) echo "speaker amplifier enable pin is not low" >&2; exit 1 ;;
esac
echo "audio modules loaded: both cards present, amplifier low"
