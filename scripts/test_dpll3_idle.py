#!/usr/bin/env python3
"""Test the kernel's dpll3-idle.c on the PC, against fake registers. Needs external/linux and gcc."""
import pathlib
import re
import shutil
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
MACH = ROOT / "external/linux/arch/arm/mach-omap2"

source = (MACH / "dpll3-idle.c").read_text()
sdrc = (MACH / "sdrc.h").read_text()
helper = re.search(r"^static inline u32 omap3_sdrc_rfr_half.*?^}\n", sdrc, re.M | re.S)
if not helper:
    sys.exit("FAIL: no omap3_sdrc_rfr_half() in sdrc.h")
with tempfile.TemporaryDirectory() as name:
    tmp = pathlib.Path(name)
    # The kernel's headers become empty files: the test defines what the code needs
    for header in re.findall(r'^#include [<"](.*)[>"]', source, re.M):
        (tmp / header).parent.mkdir(parents=True, exist_ok=True)
        (tmp / header).touch()
    shutil.copy(MACH / "dpll3-idle.c", tmp)
    (tmp / "rfr.h").write_text("".join(re.findall(r"^#define SDRC_RFR_AR.*\n", sdrc, re.M)) + helper.group())
    exe = str(tmp / "test")
    subprocess.run(["gcc", "-Wall", "-Wextra", "-Wno-sign-compare", "-Werror", "-fsanitize=address,undefined", "-fno-sanitize=shift", "-I", name, "-o", exe,
                    str(ROOT / "scripts/off-host/dpll3_idle_test.c")], check=True)
    sys.exit(subprocess.run([exe]).returncode)
