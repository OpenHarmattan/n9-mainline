#!/usr/bin/env python3
"""Test scripts/suspend-test.sh on the PC, with a fake phone in a temporary directory."""
import os
import pathlib
import re
import subprocess
import sys
import tempfile
import time

SRC_FILE = pathlib.Path(__file__).resolve().parent / "suspend-test.sh"
if not SRC_FILE.exists():
    sys.exit(f"FAIL: no {SRC_FILE}")
SRC = SRC_FILE.read_text()
SUSPEND = "echo mem >/sys/power/state"
SWITCHES = ("enable_off_mode", "core_off_budget", "suspend_off_budget")


def write(path, text, mode=0o644):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text)
    path.chmod(mode)


class Phone:
    def __init__(self, tmp, **hook):
        self.t = t = pathlib.Path(tmp)
        self.s = s = t / "sys"
        self.d = d = s / "kernel/debug/pm_debug"
        self.hook = {k.upper(): str(v) for k, v in hook.items()}
        for name, text in {
            "class/udc/x/state": "not attached", "class/power_supply/bq27/current_now": "-5000",
            "class/power_supply/bq27/voltage_now": "4000000",
            "class/power_supply/bq27/capacity": "90", "class/graphics/fb0/blank": "0",
            "class/drm/card0-DSI-1/dpms": "Off",
            "class/vtconsole/vtcon0/name": "(S) dummy device", "class/vtconsole/vtcon0/bind": "0",
            "class/vtconsole/vtcon1/name": "(M) frame buffer device", "class/vtconsole/vtcon1/bind": "1",
            "class/rtc/rtc0/since_epoch": "1000", "class/rtc/rtc0/wakealarm": "",
            "class/watchdog/watchdog0/identity": "OMAP Watchdog", "class/watchdog/watchdog0/state": "active",
            "class/watchdog/watchdog0/timeout": "30",
            "class/watchdog/watchdog1/identity": "TWL4030 Watchdog", "class/watchdog/watchdog1/state": "active",
            "class/watchdog/watchdog1/timeout": "30",
            "module/ti_sysc/parameters/wdt_in_suspend": "N", "module/printk/parameters/console_suspend": "Y",
            "module/dpll3_idle/parameters/enable": "N", "power/pm_test": "none", "power/pm_wakeup_irq": "7",
            "power/state": "mem",
        }.items():
            write(s / name, text + "\n")
        for name in (*SWITCHES, "secure_ram_saves", "secure_ram_save_fails"):
            write(d / name, "0\n")
        write(d / "suspend_max_sleeps", "0\n")
        write(d / "count", "".join(f"{p}_pwrdm (ON),OFF:0,RET:0,INA:0,ON:1\n" for p in ("mpu", "core", "per")))
        write(t / "mounts", "")
        write(t / "interrupts", "152:  0  twl4030  8 Edge  twl4030_pwrbutton\n154:  4  twl4030  10 Edge  twl4030_usb\n")
        write(t / "kmsg", "")
        write(t / "procsys/kernel/panic_on_oops", "0\n")
        write(t / "tmp/x", "")
        assert SRC.count(SUSPEND) == 1, "the script must suspend in exactly one place"
        script = SRC.replace(SUSPEND, "fake-suspend")
        script = re.sub(r"(?<!/proc)/(sys|tmp)/", rf"{t}/\1/", script)
        script = script.replace("/proc/mounts", f"{t}/mounts").replace("/proc/interrupts", f"{t}/interrupts").replace("/proc/sys/", f"{t}/procsys/").replace(">/dev/kmsg", f">>{t}/kmsg")
        write(t / "scripts/suspend-test.sh", script)
        write(t / "bin/ssh", '#!/bin/sh\nfor c; do :; done\nexec sh -c "$c"\n', 0o755)
        write(t / "bin/dmesg", f"#!/bin/sh\ncat {t}/kmsg\n", 0o755)
        write(t / "bin/sleep", "#!/bin/sh\nexec /bin/sleep 0.02\n", 0o755)
        write(t / "bin/usleep", "#!/bin/sh\n", 0o755)
        write(t / "pad", "0x0100\n")
        write(t / "bin/busybox", f'#!/bin/sh\n[ "$1" = devmem ] || exit 1\n'
              f'if [ -n "$4" ]; then echo "$4" >{t}/pad; else cat {t}/pad; fi\n', 0o755)
        # One line per suspend with everything it was entered with; then the wake-up
        write(t / "bin/fake-suspend", f"""#!/bin/sh
c={d}/count
echo "test=$(cat {s}/power/pm_test) max=$(cat {d}/suspend_max_sleeps) alarm=$(cat {s}/class/rtc/rtc0/wakealarm) wdt=$(cat {s}/module/ti_sysc/parameters/wdt_in_suspend) \
off=$(cat {d}/enable_off_mode) budget=$(cat {d}/suspend_off_budget) idle=$(cat {d}/core_off_budget) pad=$(cat {t}/pad) kmsg=$(tail -n 1 {t}/kmsg)" >>{t}/sleeps
[ -z "$BADSUM" ] || echo x >>{t}/tmp/suspend.bin
a=$(tr -dc 0-9 <{s}/class/rtc/rtc0/wakealarm); e=$(cat {s}/class/rtc/rtc0/since_epoch)
echo $((e + ${{SLEPT:-${{a:-10}}}})) >{s}/class/rtc/rtc0/since_epoch
[ -z "$WARN" ] || echo "WARNING: drivers/$WARN at x" >>{t}/kmsg
[ -z "$IRQ" ] || sed -i "/$IRQ/s/:  [0-9]*/:  9/" {t}/interrupts
[ -z "$LIT" ] || echo On >{s}/class/drm/card0-DSI-1/dpms
[ "$(cat {s}/power/pm_test)" != none ] || [ "$(cat {s}/class/vtconsole/vtcon1/bind)" = 0 ] || echo "console attached" >>{t}/sleeps
[ -z "$CABLE" ] || echo configured >{s}/class/udc/x/state
[ "$(cat {s}/power/pm_test)" = none ] || exit ${{DRYFAIL:-0}}
[ -z "$FAIL" ] || exit 1
i=0; while [ $i -lt "${{ROUNDS:-1}}" ]; do i=$((i + 1))
    [ "$i" != "${{BADROUND:-0}}" ] || {{ echo "Could not enter target state in pm_suspend" >>{t}/kmsg; continue; }}
    [ -z "$COREON" ] || echo "Powerdomain ($COREON) didn't enter target state 1
Could not enter target state in pm_suspend" >>{t}/kmsg
    [ -n "$NOMSG$COREON" ] || echo 'Successfully put all powerdomains to target state' >>{t}/kmsg
done
inc() {{ awk -v s="$1" -v n="$2" -F'[:,]' '{{ for (i = 2; i < NF; i++) if ($i == s) sub(s ":" $(i + 1), s ":" $(i + 1) + n) }} 1' $c >$c.new; mv $c.new $c; }}
[ -z "$COREON" ] || exit 1
if [ "$(cat {d}/enable_off_mode)" = 1 ] && [ -z "$NOOFF" ]; then
    inc OFF "${{OFFS:-${{ROUNDS:-1}}}}"; echo 0 >{d}/suspend_off_budget
else inc RET "${{ROUNDS:-1}}"; fi
[ -z "$BUSY" ] || exit 1
""", 0o755)

    def run(self, *args):
        env = dict(os.environ, PATH=f"{self.t}/bin:{os.environ['PATH']}", **self.hook)
        r = subprocess.run(["sh", str(self.t / "scripts/suspend-test.sh"), *args], env=env, capture_output=True, text=True)
        end = time.time() + 30
        while subprocess.run(["pgrep", "-f", f"^sh {self.t}/tmp/suspend.sh"], capture_output=True).stdout:
            assert time.time() < end, "the phone part does not end:\n" + self.log()
            time.sleep(0.05)
        return r

    def log(self):
        p = self.t / "tmp/suspend.log"
        return p.read_text() if p.exists() else ""

    def sleeps(self):
        p = self.t / "sleeps"
        return p.read_text().splitlines() if p.exists() else []

    def check_off(self):
        for n in SWITCHES:
            assert (self.d / n).read_text().strip() == "0", n + " still on"
        assert (self.s / "module/ti_sysc/parameters/wdt_in_suspend").read_text().strip() == "N"
        assert (self.s / "power/pm_test").read_text().strip() == "none"


def phone(**hook):
    return Phone(tempfile.mkdtemp(dir=TMP), **hook)


def refused(p, *args):
    p.run(*args)
    assert not p.sleeps(), f"{args} slept: {p.sleeps()}"
    assert "ERR" in p.log(), p.log()
    p.check_off()


def test_refuses_mounted_emmc():
    p = phone()
    (p.t / "mounts").write_text("/dev/mmcblk1p2 /mnt ext4 ro 0 0\n")
    refused(p, "off", "1")


def test_refuses_low_battery():
    p = phone()
    (p.s / "class/power_supply/bq27/capacity").write_text("50\n")
    refused(p, "ret", "1")
    p = phone()
    (p.s / "class/power_supply/bq27/capacity").write_text("51\n")
    p.run("ret", "1")
    assert len(p.sleeps()) == 1, p.log()


def test_refuses_without_alarm():
    for args in (("ret", "1"), ("off", "1"), ("long", "120"), ("wdt", "ret"), ("wdt", "off"), ("key",), ("usb",)):
        p = phone()
        (p.s / "class/rtc/rtc0/wakealarm").unlink()
        (p.s / "class/rtc/rtc0/wakealarm").symlink_to("/dev/null")
        refused(p, *args)


def test_refuses_dead_watchdog():
    for args in (("ret", "1"), ("off", "1"), ("wdt", "ret"), ("wdt", "off"), ("key",), ("usb",), ("dry",)):
        p = phone()
        (p.s / "module/ti_sysc/parameters/wdt_in_suspend").unlink()
        p.run(*args)
        assert not p.sleeps() and "ERR" in p.log(), (args, p.log())
        for w in "01":
            p = phone()
            (p.s / f"class/watchdog/watchdog{w}/state").write_text("inactive\n")
            refused(p, *args)
        p = phone()
        p.run(*args)
        assert "wdt=Y" in p.sleeps()[0], (args, p.sleeps())


def test_sleep_limit():
    for args in (("ret", "2"), ("off", "2")):
        p = phone()
        p.run(*args)
        assert len(p.sleeps()) == 2, p.log()
        for line in p.sleeps():
            assert 0 < int(re.search(r"alarm=\+(\d+)", line)[1]) <= 20, line
    p = phone()
    p.run("long", "300")
    assert "alarm=+300 wdt=N off=1 budget=14" in p.sleeps()[0], p.sleeps()


def test_long_sleep_was_fed():
    p = phone(rounds=5)
    p.run("long", "120")
    assert "DONE" in p.log() and "5 sleeps" in p.log(), p.log()
    p = phone(rounds=1)
    p.run("long", "120")
    assert "STOP" in p.log() and "DONE" not in p.log(), p.log()


def test_every_sleep_must_reach_its_state():
    for hook in ({"badround": 2}, {"offs": 4}):
        p = phone(rounds=5, **hook)
        p.run("long", "120")
        assert "STOP: not every sleep" in p.log() and "DONE" not in p.log(), (hook, p.log())


def test_wakeup_on_the_way_back_to_sleep():
    for args in (("feed", "1"), ("long", "60")):
        p = phone(busy=1, rounds=2)
        p.run(*args)
        assert "BUSY" in p.log() and "DONE" in p.log(), (args, p.log())
    p = phone(busy=1, rounds=2, slept=9)    # another error, not the alarm
    p.run("long", "60")
    assert "STOP" in p.log() and "DONE" not in p.log(), p.log()
    p = phone(busy=1)
    p.run("off", "1")
    assert "STOP: suspend failed" in p.log(), p.log()


def test_long_sleeps_end_by_themselves():
    for args, most in ((("long", "120"), 6), (("feed", "1"), 3), (("key", "60"), 4)):
        p = phone(rounds=5)
        p.run(*args)
        assert f"max={most} " in p.sleeps()[0], (args, p.sleeps())
        assert (p.d / "suspend_max_sleeps").read_text().strip() == "0"
        p = phone()
        (p.d / "suspend_max_sleeps").unlink()
        refused(p, *args)


def test_lost_alarm():
    for args in (("long", "100"), ("feed", "1")):
        p = phone(slept=130, rounds=5)
        p.run(*args)
        assert "STOP: awake after 130 s, long after the alarm" in p.log() and "DONE" not in p.log(), p.log()


def test_long_with_the_cable():
    p = phone(coreon="core_pwrdm", rounds=3)
    (p.s / "class/udc/x/state").write_text("configured\n")
    p.run("long", "60", "--cable")
    assert "alarm=+60 wdt=N off=0" in p.sleeps()[0] and "DONE" in p.log(), (p.sleeps(), p.log())
    for hook, why in (({"coreon": "per_pwrdm"}, "not every sleep"), ({"fail": 1}, "suspend failed")):
        p = phone(rounds=3, **hook)
        (p.s / "class/udc/x/state").write_text("configured\n")
        p.run("long", "60", "--cable")
        assert "STOP: " + why in p.log(), (hook, p.log())
    p = phone(coreon="core_pwrdm", rounds=3)    # without the cable it is an error
    p.run("long", "60")
    assert "STOP: not every sleep" in p.log(), p.log()
    p = phone(coreon="core_pwrdm")
    p.run("ret", "1", "--cable")
    assert "STOP: suspend failed" in p.log(), p.log()


def test_feed_sweeps_once_the_edge_is_found():
    p = phone(rounds=2)
    p.run("feed", "14")
    ms = [int(x) for x in re.findall(r"FEED .* started (\d+) ms", p.log())]
    assert len(ms) == 14 and [x - ms[2] for x in ms[3:]] == [6, 12, 18, 24, 30, 36, 0, 6, 12, 18, 24], ms


def test_feed():
    p = phone()
    p.run("feed", "3")
    assert len(p.sleeps()) == 3 and "DONE" in p.log(), (p.sleeps(), p.log())
    assert all("alarm=+26 wdt=N off=1 budget=3" in x for x in p.sleeps()), p.sleeps()
    p.check_off()
    # The next sleep starts later if the alarm came after the feeding, earlier if before
    for rounds, want in ((2, [890, 905, 912]), (1, [890, 875, 868])):
        p = phone(rounds=rounds)
        p.run("feed", "3")
        assert [int(x) for x in re.findall(r"FEED .* started (\d+) ms", p.log())] == want, p.log()


def test_display_stays_off():
    p = phone()
    p.run("off", "2")
    assert len(p.sleeps()) == 2 and "DONE" in p.log(), (p.sleeps(), p.log())
    assert (p.s / "class/vtconsole/vtcon1/bind").read_text().strip() == "1"
    assert (p.s / "class/vtconsole/vtcon0/bind").read_text().strip() == "0"
    p = phone(lit=1)
    p.run("off", "2")
    assert len(p.sleeps()) == 1 and "STOP: the display is on again" in p.log(), p.log()
    p.check_off()
    p = phone()
    (p.s / "class/drm/card0-DSI-1/dpms").write_text("On\n")
    refused(p, "off", "1")


def test_wrong_checksum_stops():
    p = phone(badsum=1)
    p.run("off", "3")
    assert len(p.sleeps()) == 1 and "WRONG" in p.log(), p.log()
    p.check_off()


def test_kernel_warning_stops():
    for args in (("ret", "2"), ("off", "2"), ("dry",)):
        p = phone(warn="regulator/core.c:3265")
        p.run(*args)
        assert len(p.sleeps()) == 1 and "STOP: new kernel warning" in p.log(), (args, p.log())
        p = phone(warn="gpu/drm/omapdrm/omap_overlay.c:123")
        p.run(*args)
        assert "DONE" in p.log(), (args, p.log())


def test_stops_if_not_off():
    p = phone(nooff=1)
    p.run("off", "3")
    assert len(p.sleeps()) == 1 and "STOP" in p.log(), p.log()
    p.check_off()


def test_switches_off_at_the_end():
    for hook in ({}, {"cable": 1}, {"fail": 1}):
        for args in (("off", "2"), ("ret", "2"), ("dry",)):
            p = phone(**hook)
            p.run(*args)
            assert p.sleeps(), p.log()
            p.check_off()
            if hook and args != ("dry",):
                assert len(p.sleeps()) == 1, (hook, args, p.log())


def test_watchdog_must_reset():
    for args in (("wdt", "ret"), ("wdt", "off"), ("wdt", "off", "--connected")):
        p = phone()
        p.run(*args)
        assert "alarm=+45 wdt=Y" in p.sleeps()[0], p.sleeps()
        assert (p.t / "procsys/kernel/panic_on_oops").read_text() == "1\n", "a crash would leave no log"
        assert "FAIL" in p.log() and "DONE" not in p.log(), (args, p.log())
        p.check_off()


def test_watchdog_late_alarm():
    p = phone()
    p.run("wdt", "ret", "--late")
    assert "alarm=+90 wdt=Y off=0" in p.sleeps()[0] and "FAIL" in p.log(), (p.sleeps(), p.log())
    p.check_off()


def test_early_wakeup():
    for args in (("ret", "2"), ("off", "2"), ("long", "100")):
        p = phone(slept=3)
        p.run(*args)
        assert len(p.sleeps()) == 1 and "STOP" in p.log() and "DONE" not in p.log(), (args, p.log())


def test_key_and_usb():
    for mode, irq in (("key", "pwrbutton"), ("usb", "twl4030_usb")):
        p = phone(slept=6, irq=irq, cable=1)
        p.run(mode)
        assert "alarm=+20 wdt=Y off=1" in p.sleeps()[0] and "DONE" in p.log(), (p.sleeps(), p.log())
        p = phone(slept=6, cable=1)    # something else woke it
        p.run(mode)
        assert "STOP: awake early, but no interrupt" in p.log() and "DONE" not in p.log(), p.log()
        p = phone()    # only the alarm woke it
        p.run(mode)
        assert "STOP" in p.log() and "DONE" not in p.log(), p.log()
    p = phone(slept=60, irq="pwrbutton", rounds=3)
    p.run("key", "120")
    assert "alarm=+120 wdt=N off=1 budget=6" in p.sleeps()[0] and "DONE" in p.log(), (p.sleeps(), p.log())
    p = phone(slept=6, irq="twl4030_usb")
    p.run("usb")
    assert "STOP: the cable is not in" in p.log(), p.log()


def test_real_sleep_needs_the_kernels_word():
    p = phone(nomsg=1)
    p.run("ret", "2")
    assert len(p.sleeps()) == 1 and "STOP" in p.log(), p.log()


def test_pm_test_left_on():
    p = phone()
    (p.s / "power/pm_test").write_text("core\n")
    refused(p, "ret", "1")


def test_one_at_a_time():
    p = phone()
    write(p.t / "tmp/suspend.lock/pid", f"{os.getpid()}\n")
    p.run("off", "1")
    assert not p.sleeps() and "ERR" in p.log(), p.log()
    write(p.t / "tmp/suspend.lock/pid", "99999999\n")    # left by one that was killed
    p.run("off", "1")
    assert len(p.sleeps()) == 1, p.log()
    assert not (p.t / "tmp/suspend.lock").exists()


def test_watchdog_checked_before_each_sleep():
    p = phone()
    hook = p.t / "bin/fake-suspend"
    hook.write_text(hook.read_text() + f"echo inactive >{p.s}/class/watchdog/watchdog0/state\n")
    p.run("off", "3")
    assert len(p.sleeps()) == 1 and "ERR" in p.log(), p.log()


def test_cable():
    for args, ok in ((("ret", "1", "--cable"), True), (("wdt", "ret", "--cable"), True)):
        p = phone()
        (p.s / "class/udc/x/state").write_text("configured\n")
        p.run(*args)
        assert (len(p.sleeps()) == 1) == ok, p.log()


def test_full_kernel_log():
    p = phone()
    write(p.t / "bin/dmesg", f"#!/bin/sh\ntail -n 4 {p.t}/kmsg\n", 0o755)
    (p.t / "kmsg").write_text("old\n" * 9)
    hook = p.t / "bin/fake-suspend"
    hook.write_text(hook.read_text() + f"echo 'new oops' >>{p.t}/kmsg\n")
    p.run("off", "1")
    assert "KMSG new oops" in p.log() and "KMSG old" not in p.log(), p.log()


def test_kmsg_first():
    p = phone()
    p.run("off", "3")
    assert [re.search("kmsg=(.*)", x)[1] for x in p.sleeps()] == [f"suspend-test: off {k}/3" for k in (1, 2, 3)], p.sleeps()
    assert "DONE" in p.log(), p.log()


def test_states():
    p = phone()
    p.run("ret", "1")
    assert "off=0 budget=0 idle=0" in p.sleeps()[0], p.sleeps()
    p = phone()
    p.run("off", "1")
    assert "off=1 budget=1 idle=0 pad=0x0100" in p.sleeps()[0], p.sleeps()
    p = phone()
    p.run("off", "1", "--parked")
    assert "pad=0x011f" in p.sleeps()[0], p.sleeps()
    p = phone()
    p.run("wdt", "off")
    assert "off=1 budget=1 idle=0 pad=0x011f" in p.sleeps()[0], p.sleeps()
    assert (p.t / "pad").read_text().strip() == "0x0100", "pad left parked"
    p = phone()
    p.run("wdt", "off", "--connected")
    assert "off=1 budget=1 idle=0 pad=0x0100" in p.sleeps()[0], p.sleeps()
    p = phone()
    p.run("wdt", "ret")
    assert "off=0 budget=0" in p.sleeps()[0], p.sleeps()


def test_dry():
    p = phone()
    p.run("dry")
    assert [x.split()[0] for x in p.sleeps()] == [f"test={x}" for x in "freezer devices platform processors core".split()], p.log()
    p = phone(dryfail=1)
    p.run("dry")
    assert len(p.sleeps()) == 1 and "STOP" in p.log(), p.log()
    p = phone(fail=1)
    (p.s / "power/pm_test").unlink()
    p.run("dry")
    assert not p.sleeps() and "ERR" in p.log(), "slept for real without pm_test"


def test_usage():
    for args in ((), ("off",), ("off", "x"), ("ret", "0"), ("long", "5000"), ("long", "29"), ("key", "20"), ("long", "60", "--late"), ("feed",), ("wdt",), ("wdt", "ret", "--connected"), ("wdt", "off", "--late"), ("off", "1", "--cable"), ("boom",)):
        p = phone()
        assert p.run(*args).returncode == 2, args
        assert not p.sleeps()


with tempfile.TemporaryDirectory() as TMP:
    bad = 0
    for name, test in list(globals().items()):
        if name.startswith("test_"):
            try:
                test()
                print("ok", name)
            except (AssertionError, IndexError) as e:
                bad = 1
                print("FAILED", name, e)
sys.exit(bad)
