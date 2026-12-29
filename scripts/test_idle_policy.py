#!/usr/bin/env python3
"""Test the kernel's limit on the idle states (OFF mode) on the PC. Needs external/linux and gcc."""
import pathlib
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
MACH = ROOT / "external/linux/arch/arm/mach-omap2"

if not (MACH / "idle-policy-3xxx.h").exists():
    sys.exit("FAIL: no idle-policy-3xxx.h in " + str(MACH))
with tempfile.TemporaryDirectory() as tmp:
    exe = tmp + "/test"
    # -iquote: only this header, not the kernel's other ones
    subprocess.run(["gcc", "-Wall", "-Wextra", "-Werror", "-fsanitize=address,undefined", "-iquote", str(MACH),
                    "-o", exe, str(ROOT / "scripts/off-host/idle_policy_test.c")], check=True)
    sys.exit(subprocess.run([exe]).returncode)
