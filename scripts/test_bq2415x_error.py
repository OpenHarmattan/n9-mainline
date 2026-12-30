#!/usr/bin/env python3
"""Test that the bq2415x charger driver's work does not wait for itself after a fault, on the PC. Needs external/linux and gcc."""
import pathlib
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
SRC = (ROOT / "external/linux/drivers/power/supply/bq2415x_charger.c").read_text()
START, END = "static void bq2415x_set_autotimer(", "static void bq2415x_timer_work("
if SRC.count(START) != 1 or SRC.count(END) != 1:
    sys.exit("FAIL: cannot find the code in drivers/power/supply/bq2415x_charger.c")
with tempfile.TemporaryDirectory() as tmp:
    pathlib.Path(tmp, "bq2415x-extract.h").write_text(SRC[SRC.index(START):SRC.index(END)])
    exe = f"{tmp}/test"
    subprocess.run(["gcc", "-Wall", "-Wextra", "-Werror", "-Wno-unused-parameter", "-fsanitize=address,undefined",
                    "-iquote", tmp, "-o", exe, str(ROOT / "scripts/off-host/bq2415x_error_test.c")], check=True)
    sys.exit(subprocess.run([exe]).returncode)
