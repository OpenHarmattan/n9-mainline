#!/usr/bin/env python3
"""Test the suspend and resume code of musb's OMAP glue on the PC. Needs external/linux and gcc."""
import pathlib
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
SRC = (ROOT / "external/linux/drivers/usb/musb/omap2430.c").read_text()
START, END = "static int omap2430_runtime_suspend(", "static const struct dev_pm_ops omap2430_pm_ops"
if SRC.count(START) != 1 or SRC.count(END) != 1:
    sys.exit("FAIL: cannot find the code in drivers/usb/musb/omap2430.c")
with tempfile.TemporaryDirectory() as tmp:
    pathlib.Path(tmp, "musb-resume-extract.h").write_text(SRC[SRC.index(START):SRC.index(END)])
    exe = f"{tmp}/test"
    subprocess.run(["gcc", "-Wall", "-Wextra", "-Werror", "-Wno-unused-parameter", "-fsanitize=address,undefined",
                    "-iquote", tmp, "-o", exe, str(ROOT / "scripts/off-host/musb_resume_test.c")], check=True)
    sys.exit(subprocess.run([exe]).returncode)
