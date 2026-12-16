#!/bin/sh
# Check that every line of kernel/n9.config survived into the final .config.
# Usage: scripts/check-config.sh [.config]   (default build/kernel/.config)
set -eu
cd "$(dirname "$0")/.."
CFG=${1:-build/kernel/.config}
bad=0
while IFS= read -r l; do
    case "$l" in
    CONFIG_*=*)
        grep -qxF "$l" "$CFG" || { echo "MISSING: $l (have: $(grep "^${l%%=*}=" "$CFG" || echo unset))"; bad=1; } ;;
    "# CONFIG_"*" is not set")
        s=${l#\# }; s=${s%% *}
        if grep -q "^$s=" "$CFG"; then echo "SHOULD BE UNSET: $(grep "^$s=" "$CFG")"; bad=1; fi ;;
    esac
done < kernel/n9.config
[ $bad = 0 ] && echo "config fragment: all lines present"
exit $bad
