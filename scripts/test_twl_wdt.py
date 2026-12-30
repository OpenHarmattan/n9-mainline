#!/usr/bin/env python3
"""Test the TWL4030 watchdog driver's stop and suspend code on the PC. Needs external/linux and gcc."""
import pathlib
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
SRC = (ROOT / "external/linux/drivers/watchdog/twl4030_wdt.c").read_text()
RANGES = (("struct twl4030_wdt {", "static int twl4030_wdt_set_timeout("),
          ("static int twl4030_wdt_suspend(", "static const struct dev_pm_ops twl4030_wdt_pm_ops"))
if any(SRC.count(mark) != 1 for r in RANGES for mark in r):
    sys.exit("FAIL: cannot find the code in drivers/watchdog/twl4030_wdt.c")
with tempfile.TemporaryDirectory() as tmp:
    pathlib.Path(tmp, "twl-wdt-extract.h").write_text(
        "".join(SRC[SRC.index(a):SRC.index(b)] for a, b in RANGES))
    exe = f"{tmp}/test"
    subprocess.run(["gcc", "-Wall", "-Wextra", "-Werror", "-Wno-unused-parameter", "-fsanitize=address,undefined",
                    "-iquote", tmp, "-o", exe, str(ROOT / "scripts/off-host/twl_wdt_test.c")], check=True)
    sys.exit(subprocess.run([exe]).returncode)
