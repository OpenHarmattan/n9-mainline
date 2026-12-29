#!/usr/bin/env python3
"""Test scripts/power-log.sh (modes off and mpuoff) on the PC, with a fake phone in a temporary directory."""
import os
import pathlib
import re
import subprocess
import sys
import tempfile
import time

SRC = (pathlib.Path(__file__).resolve().parent / "power-log.sh").read_text()
COUNT = "".join(f"{d}_pwrdm (ON),OFF:0,RET:1,INA:0,ON:1\n" for d in "mpu core per cam dss iva2 sgx usbhost".split())


def write(path, text, mode=0o644):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text)
    path.chmod(mode)


class Phone:
    def __init__(self, tmp):
        self.t = t = pathlib.Path(tmp)
        s, d = t / "sys", t / "sys/kernel/debug/pm_debug"
        files = {
            "class/udc/x/state": "configured", "class/regulator/r/name": "vmmc2", "class/regulator/r/num_users": "0",
            "class/power_supply/bq27/current_now": "-13000", "class/power_supply/bq27/voltage_now": "4100000",
            "class/power_supply/bq27/temp": "270", "class/graphics/fb0/blank": "0",
            "module/dpll3_idle/parameters/enable": "0", "module/dpll3_idle/parameters/stops": "0",
            "module/dpll3_idle/parameters/refused": "0",
            "devices/system/cpu/cpu0/cpuidle/state0/name": "C1", "devices/system/cpu/cpu0/cpuidle/state0/usage": "5",
            "devices/system/cpu/cpu0/cpuidle/state0/disable": "0",
        }
        for name, text in files.items():
            write(s / name, text + "\n")
        for name in ("enable_off_mode", "core_off_budget", "secure_ram_saves", "secure_ram_save_fails", "secure_ram_save_ret"):
            write(d / name, "0\n")
        write(d / "count", COUNT)
        write(d / "time", COUNT)
        write(t / "tmp/x", "")
        script = re.sub(r"/(sys|tmp)/", rf"{t}/\1/", SRC)
        script = script.replace("/proc/mounts", f"{t}/mounts").replace("sleep 8", "sleep 1")
        write(t / "mounts", "")
        write(t / "scripts/power-log.sh", script)
        write(t / "bin/ssh", '#!/bin/sh\nfor c; do :; done\nexec sh -c "$c"\n', 0o755)
        write(t / "bin/dmesg", "#!/bin/sh\necho boot\n", 0o755)
        write(t / "bin/busybox", '#!/bin/sh\n[ "$1" = awk ] && { shift; exec awk "$@"; }\necho 0x0\n', 0o755)
        # the cable comes back in phase $CABLE, and the RAM is wrong from then on
        write(t / "bin/sleep", f"""#!/bin/sh
if [ -n "$CABLE" ] && grep -q "^PHASE $CABLE " {t}/tmp/power.log 2>/dev/null; then
    echo configured >{s}/class/udc/x/state; echo bad >>{t}/tmp/sum.bin
fi
exec /bin/sleep 0.3
""", 0o755)

    def start(self, *args, cable=""):
        env = dict(os.environ, PATH=f"{self.t}/bin:{os.environ['PATH']}", CABLE=cable)
        return subprocess.run(["sh", str(self.t / "scripts/power-log.sh"), *args], env=env, capture_output=True, text=True)

    def unplug(self):
        (self.t / "sys/class/udc/x/state").write_text("not attached\n")

    def log(self):
        return (self.t / "tmp/power.log").read_text()

    def running(self):
        return subprocess.run(["pgrep", "-f", f"^sh {self.t}/tmp/power"], capture_output=True, text=True).stdout.split()

    def finish(self):
        end = time.time() + 60
        while self.running():
            assert time.time() < end, "the phone script does not end:\n" + self.log()
            time.sleep(0.1)

    def switches(self):
        d = self.t / "sys/kernel/debug/pm_debug"
        return [(d / n).read_text().strip() for n in ("enable_off_mode", "core_off_budget")]


def early_cable(mode, phase):
    """The cable comes back in an OFF phase: the RAM is still checked and the counts are printed."""
    with tempfile.TemporaryDirectory() as tmp:
        p = Phone(tmp)
        r = p.start(*mode, cable=phase)
        assert r.returncode == 0, r.stdout + r.stderr
        p.unplug()
        p.finish()
        log = p.log()
        assert f"cable back in phase {phase}" in log, log
        assert "WRONG checksum" in log, "wrong RAM not reported:\n" + log
        assert re.search(r"^checksums \d+, wrong 1$", log, re.M), log
        assert re.search(r"^OFF end: switch 0 ", log, re.M), log
        assert p.switches() == ["0", "0"], p.switches()


def full_run(mode, sums):
    """A run to the end has one summary and right checksums."""
    with tempfile.TemporaryDirectory() as tmp:
        p = Phone(tmp)
        r = p.start(*mode)
        assert r.returncode == 0, r.stdout + r.stderr
        p.unplug()
        p.finish()
        log = p.log()
        assert re.findall(r"^checksums .*", log, re.M) == [f"checksums {sums}, wrong 0"], log
        assert "DONE at" in log and "WRONG" not in log, log
        assert p.switches() == ["0", "0"], p.switches()


def second_start():
    """A second start is refused and leaves the armed run alone. A signal resets the switches."""
    with tempfile.TemporaryDirectory() as tmp:
        p = Phone(tmp)
        assert p.start("off", "1", "100").returncode == 0
        first = p.running()
        r = p.start("off", "1", "1")
        try:
            assert r.returncode != 0 and "still" in r.stdout + r.stderr, r.stdout + r.stderr
            assert p.running() == first, "another script runs"
            assert "BUDGET=100" in (p.t / "tmp/power.sh").read_text()
            (p.t / "sys/kernel/debug/pm_debug/core_off_budget").write_text("7\n")
        finally:
            for pid in p.running():
                os.kill(int(pid), 15)
        p.finish()
        assert p.switches() == ["0", "0"], p.switches()


failed = 0
for name, test in {
    "off, early cable": lambda: early_cable(("off", "2", "5"), "off1"),
    "mpuoff, early cable": lambda: early_cable(("mpuoff", "2"), "mpuoff1"),
    "off, full run": lambda: full_run(("off", "1", "5"), 6),
    "second start": second_start,
}.items():
    try:
        test()
        print("ok", name)
    except AssertionError as e:
        failed += 1
        print("FAIL", name, "\n", str(e)[-1200:])
sys.exit(bool(failed))
