#!/usr/bin/env python3
"""Test omap_device's noirq suspend and resume on the PC. Needs external/linux and gcc."""
import pathlib
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
SRC = (ROOT / "external/linux/arch/arm/mach-omap2/omap_device.c").read_text()
START, END = "static int _od_suspend_noirq(", "#else\n#define _od_suspend_noirq NULL"
if SRC.count(START) != 1 or SRC.count(END) != 1:
    sys.exit("FAIL: cannot find the noirq code in omap_device.c")
with tempfile.TemporaryDirectory() as tmp:
    pathlib.Path(tmp, "od-noirq-extract.h").write_text(SRC[SRC.index(START):SRC.index(END)])
    exe = f"{tmp}/od_noirq_test"
    subprocess.run(["gcc", "-Wall", "-Wextra", "-Werror", "-fsanitize=address,undefined", "-iquote", tmp,
                    "-o", exe, str(ROOT / "scripts/off-host/od_noirq_test.c")], check=True)
    sys.exit(subprocess.run([exe]).returncode)
