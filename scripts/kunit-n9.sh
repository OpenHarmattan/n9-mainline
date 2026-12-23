#!/bin/sh
# KUnit tests (UML) of the N9 vibrator core. Run: scripts/dev.sh scripts/kunit-n9.sh
cd /work/external/linux && unset ARCH CROSS_COMPILE; export TMPDIR=/tmp && mkdir -p /work/build/kunit-n9 &&
exec ./tools/testing/kunit/kunit.py run --build_dir=/work/build/kunit-n9 --jobs=$(nproc) --timeout=60 --kunitconfig=/work/kernel/kunit-n9.config "${@:-n9-vibra*}"
