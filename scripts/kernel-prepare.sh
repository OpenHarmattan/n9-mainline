#!/bin/sh
# Create external/linux from scratch: mainline at the tag in kernel/BASE plus kernel/patches
# on branch "n9". Refuses to touch an existing tree (work there with git, then re-export:
#   git -C external/linux format-patch --no-signature -o ../../kernel/patches $(cat kernel/BASE)
set -eu
cd "$(dirname "$0")/.."
BASE=$(cat kernel/BASE)
[ -e external/linux ] && { echo "external/linux exists; not touching it" >&2; exit 1; }
git clone --shallow-since=2025-06-01 --branch "$BASE" --single-branch \
    https://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git external/linux
git -C external/linux switch -c n9
git -C external/linux am "$PWD"/kernel/patches/*.patch
