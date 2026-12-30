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
SRC = (MACH / "pm34xx.c").read_text()
START, END = "#define GPIO_HOLD_BANKS", "static void omap34xx_save_context("
if SRC.count(START) != 1 or SRC.count(END) != 1:
    sys.exit("FAIL: cannot find the GPIO hold code in pm34xx.c")
bad = 0
with tempfile.TemporaryDirectory() as tmp:
    pathlib.Path(tmp, "gpio-hold-extract.h").write_text(SRC[SRC.index(START):SRC.index(END)])
    for name in ("gpio_pads_test", "gpio_hold_test"):
        exe = f"{tmp}/{name}"
        # -iquote: only this header, not the kernel's other ones
        subprocess.run(["gcc", "-Wall", "-Wextra", "-Werror", "-Wno-sign-compare", "-fsanitize=address,undefined", "-iquote", str(MACH),
                        "-iquote", tmp, "-o", exe, str(ROOT / f"scripts/off-host/{name}.c")], check=True)
        bad |= subprocess.run([exe]).returncode
sys.exit(bad)
