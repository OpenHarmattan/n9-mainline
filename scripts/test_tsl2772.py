#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Host tests for the kernel's tsl2772 driver.

Compiles the whole driver against a small mock kernel with a simulated chip (scripts/tsl2772-host).
Usage: python3 -I scripts/test_tsl2772.py [TEST...]   default: all tests
"""
from pathlib import Path
import re
import subprocess
import sys
import tempfile

root = Path(__file__).resolve().parents[1]
host = root / "scripts/tsl2772-host"
linux = root / "external/linux"
driver = linux / "drivers/iio/light/tsl2772.c"
TESTS = ["errors", "dark", "calc", "coef", "wait", "gain", "auto"]

tests = sys.argv[1:] or TESTS
with tempfile.TemporaryDirectory() as tmp:
    inc = Path(tmp) / "include"
    for header in re.findall(r"#include <(linux/[^>]+)>", driver.read_text()):
        path = inc / header
        path.parent.mkdir(parents=True, exist_ok=True)
        real = linux / "include" / header
        if "platform_data" in header:
            path.write_text(f'#include "{real}"\n')
        elif header == "linux/errno.h":  # glibc's errno.h needs the real one
            path.write_text("#include_next <linux/errno.h>\n")
        else:
            path.write_text('#include "mock.h"\n')
    exe = Path(tmp) / "test"
    subprocess.run(["cc", "-g", "-Wall", "-Wno-unused-parameter", "-Wno-unused-function",
                    "-fsanitize=address,undefined", "-fno-sanitize-recover=all",
                    f"-I{inc}", f"-I{host}", f'-DDRIVER="{driver}"',
                    *(f"-DTEST_{t.upper()}" for t in tests),
                    str(host / "test.c"), "-o", str(exe)], check=True)
    subprocess.run([str(exe), *tests], check=True)
print("tsl2772:", ", ".join(tests), "passed")
