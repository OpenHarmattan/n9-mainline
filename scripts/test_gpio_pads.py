#!/usr/bin/env python3
"""Test the kernel's GPIO-to-pad table (OFF mode, erratum 1.45) on the PC. Needs external/linux and gcc."""
import pathlib
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
MACH = ROOT / "external/linux/arch/arm/mach-omap2"

if not (MACH / "gpio-pads-3xxx.h").exists():
    sys.exit("FAIL: no gpio-pads-3xxx.h in " + str(MACH))
with tempfile.TemporaryDirectory() as tmp:
    exe = tmp + "/test"
    # -iquote: only this header, not the kernel's other ones
    subprocess.run(["gcc", "-Wall", "-Wextra", "-Werror", "-fsanitize=address,undefined", "-iquote", str(MACH),
                    "-o", exe, str(ROOT / "scripts/off-host/gpio_pads_test.c")], check=True)
    sys.exit(subprocess.run([exe]).returncode)
