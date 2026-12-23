"""The N9 vibrator test client against a fake evdev, and its trace checks. No phone needed."""
import importlib.util
from pathlib import Path
import signal
import types
import unittest
from unittest import mock

SPEC = importlib.util.spec_from_file_location(
    "vibra_test", Path(__file__).with_name("vibra_test.py"))
vt = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(vt)

EV_FF, FF_RUMBLE, EFFECT_ID = 0x15, 0x50, 3


class FakeEvdev:
    """The parts of python-evdev 1.9.1 the client uses; log holds what reached the kernel."""

    def __init__(self, devices):
        self.log = []
        self.write_error = None
        fake = self

        class InputDevice:
            def __init__(self, path):
                self.path = path
                self.name, self.caps = devices[path]

            def capabilities(self):
                return self.caps

            def upload_effect(self, effect):
                fake.log.append(("upload", effect.type, effect.id, effect.ff_replay.length,
                                 effect.u.ff_rumble_effect.strong_magnitude))
                return EFFECT_ID

            def write(self, kind, code, value):
                fake.log.append(("write", kind, code, value))
                if value and fake.write_error:
                    raise fake.write_error

            def erase_effect(self, number):
                fake.log.append(("erase", number))

            def close(self):
                fake.log.append(("close", self.path))

        def record(**fields):
            return types.SimpleNamespace(**fields)

        self.module = types.SimpleNamespace(
            InputDevice=InputDevice, list_devices=lambda: list(devices),
            ecodes=types.SimpleNamespace(EV_FF=EV_FF, FF_RUMBLE=FF_RUMBLE),
            ff=types.SimpleNamespace(
                Rumble=lambda strong, weak: record(strong_magnitude=strong, weak_magnitude=weak),
                EffectType=lambda ff_rumble_effect: record(ff_rumble_effect=ff_rumble_effect),
                Trigger=lambda button, interval: record(button=button, interval=interval),
                Replay=lambda length, delay: record(length=length, delay=delay),
                Effect=lambda type, id, direction, trigger, replay, u: record(
                    type=type, id=id, direction=direction, ff_trigger=trigger,
                    ff_replay=replay, u=u)))


VIBRA = ("Nokia N9 vibrator", {EV_FF: [FF_RUMBLE]})
START, STOP = ("write", EV_FF, EFFECT_ID, 1), ("write", EV_FF, EFFECT_ID, 0)
ERASE, CLOSE = ("erase", EFFECT_ID), ("close", "/dev/input/event5")


class PlayTests(unittest.TestCase):
    def setUp(self):
        self.fake = FakeEvdev({"/dev/input/event0": ("Keys", {}), "/dev/input/event5": VIBRA})

    def play(self, mode, ms=None, on_sleep=None):
        def sleep(seconds):
            self.fake.log.append(("sleep", round(seconds, 3)))
            if on_sleep:
                on_sleep()
        with mock.patch.object(vt.time, "sleep", sleep):
            vt.play(self.fake.module, mode, ms)

    def driven(self):
        return [entry for entry in self.fake.log if entry[0] in ("upload", "write")]

    def test_wrong_device_is_refused(self):
        self.fake = FakeEvdev({"/dev/input/event0": ("Other vibrator", {EV_FF: [FF_RUMBLE]})})
        with self.assertRaisesRegex(vt.TestError, "no .Nokia N9 vibrator"):
            self.play("pulse")
        self.assertEqual(self.driven(), [])

    def test_two_devices_are_refused(self):
        self.fake = FakeEvdev({"/dev/input/event1": VIBRA, "/dev/input/event2": VIBRA})
        with self.assertRaisesRegex(vt.TestError, "several"):
            self.play("pulse")
        self.assertEqual(self.driven(), [])

    def test_missing_rumble_is_refused(self):
        self.fake = FakeEvdev({"/dev/input/event5": ("Nokia N9 vibrator", {EV_FF: [0x51]})})
        with self.assertRaisesRegex(vt.TestError, "FF_RUMBLE"):
            self.play("pulse")
        self.assertEqual(self.driven(), [])
        self.assertIn(CLOSE, self.fake.log)

    def test_durations_outside_the_envelope_are_refused(self):
        for ms in (-1, 0, 9, 1001, 65536):
            with self.subTest(ms=ms), self.assertRaisesRegex(vt.TestError, "10.*1000"):
                self.play("pulse", ms)
        self.assertEqual(self.fake.log, [])

    def test_probe_never_uploads(self):
        self.play("probe")
        self.assertEqual(self.driven(), [])
        self.assertIn(CLOSE, self.fake.log)

    def test_pulse_is_short_finite_and_cleaned_up(self):
        self.play("pulse")
        upload = self.fake.log[1]
        self.assertEqual(upload[:4], ("upload", FF_RUMBLE, -1, 20))
        self.assertGreater(upload[4], 0)
        self.assertEqual(self.fake.log[2], START)
        self.assertEqual(self.fake.log[3][0], "sleep")
        self.assertGreater(self.fake.log[3][1], 0.02)
        self.assertEqual(self.fake.log[4:], [STOP, ERASE, CLOSE])

    def test_stop_comes_before_the_effect_ends(self):
        self.play("stop")
        upload, start, sleep, stop = self.fake.log[1:5]
        self.assertEqual((start, stop), (START, STOP))
        self.assertLess(sleep[1] * 1000, upload[3] / 2)

    def test_close_sends_neither_stop_nor_erase(self):
        self.play("close")
        self.assertEqual(self.fake.log[2], START)
        self.assertLess(self.fake.log[3][1] * 1000, self.fake.log[1][3] / 2)
        self.assertEqual(self.fake.log[4:], [CLOSE])

    def test_interrupt_kills_itself_while_playing(self):
        class Killed(BaseException):
            pass

        def kill(pid, number):
            self.assertEqual((pid, number), (vt.os.getpid(), signal.SIGKILL))
            self.assertEqual(self.fake.log[2], START)
            self.assertNotIn(STOP, self.fake.log)
            raise Killed
        with mock.patch.object(vt.os, "kill", kill), self.assertRaises(Killed):
            self.play("interrupt")

    def test_repeat_starts_three_times_with_a_rest_before_the_third(self):
        self.play("repeat")
        self.assertEqual(self.fake.log.count(START), 3)
        starts = [i for i, entry in enumerate(self.fake.log) if entry == START]
        length = self.fake.log[1][3] / 1000
        between = [sum(e[1] for e in self.fake.log[a:b] if e[0] == "sleep")
                   for a, b in zip(starts, starts[1:])]
        self.assertTrue(length < between[0] < 1.5 * length, between)
        self.assertGreater(sum(between), 2.5 * length)
        self.assertEqual(self.fake.log[-3:], [STOP, ERASE, CLOSE])

    def test_interrupted_playback_is_stopped(self):
        def interrupted():
            raise SystemExit(143)
        with self.assertRaises(SystemExit):
            self.play("pulse", on_sleep=interrupted)
        self.assertEqual(self.fake.log[-3:], [STOP, ERASE, CLOSE])

    def test_failed_start_is_cleaned_up(self):
        self.fake.write_error = OSError("gone")
        with self.assertRaises(OSError):
            self.play("pulse")
        self.assertEqual(self.fake.log[-3:], [STOP, ERASE, CLOSE])


# The first two words of the waveform (0xaaaaaaaa 0xaaad5555, see the KUnit test) in memory order.
TX = "-".join(["aa"] * 4 + ["55", "55", "ad", "aa"] + ["00"] * 56)


class Trace:
    """Builds an ftrace text log."""

    def __init__(self):
        self.lines = ["# tracer: nop", "#"]
        self.at = 100_000_000  # us

    def event(self, text, us=0):
        self.at += us
        self.lines.append(f"   kworker/0:1H-55   [000] .....   {self.at // 10**6}."
                          f"{self.at % 10**6:06d}: {text}")
        return self

    def power(self, on, us=0, gpio=694):
        return self.event(f"gpio_value: {gpio} set {int(on)}", us)

    def send(self, count=1, length=612, us=6600, gap=100, spi="spi1.0", tx=TX):
        for _ in range(count):
            self.event(f"spi_transfer_start: {spi} 9f2b1c3d len={length} tx=[{tx}] rx=[]", gap)
            self.event(f"spi_transfer_stop: {spi} 9f2b1c3d len={length} tx=[{tx}] rx=[]", us)
        return self

    def pulse(self, count):
        return self.power(1).event("other: x", 1000).send(count).power(0, 50)

    def text(self, written=None):
        kept = len(self.lines) - 2
        head = f"# entries-in-buffer/entries-written: {kept}/{written or kept}   #P:1"
        return "\n".join([self.lines[0], head, *self.lines[1:]]) + "\n"


class CheckTests(unittest.TestCase):
    def check(self, mode, trace, ms=None, written=None):
        return vt.check(trace.text(written), mode, "spi1.0", 694, ms)

    def good(self, *args, **kwargs):
        report, problems = self.check(*args, **kwargs)
        self.assertEqual(problems, [])
        return report

    def bad(self, pattern, *args, **kwargs):
        _, problems = self.check(*args, **kwargs)
        self.assertRegex("\n".join(problems), pattern)

    def test_timing_reports_length_and_gaps(self):
        report = self.good("timing", Trace().send(20).send(1, gap=900).send(20))
        self.assertEqual(report["transfers"], 41)
        self.assertEqual(report["transfer_us"], {"min": 6600, "median": 6600, "max": 6600})
        self.assertEqual(report["gap_us"], {"min": 100, "median": 100, "max": 900})

    def test_timing_fails_if_the_amplifier_is_ever_powered(self):
        self.bad("powered 1 time", "timing", Trace().pulse(30))

    def test_timing_needs_enough_transfers(self):
        self.bad("only 3 transfers", "timing", Trace().send(3))

    def test_probe_allows_nothing(self):
        self.good("probe", Trace())
        self.bad("transfers", "probe", Trace().send(1))
        self.bad("powered", "probe", Trace().power(1).power(0, 10))

    def test_good_pulse(self):
        report = self.good("pulse", Trace().pulse(3))
        self.assertEqual(report["on_ms"], [21.1])

    def test_wrong_length_rate_and_waveform(self):
        self.bad("608 bytes", "pulse", Trace().power(1).send(2, length=608).power(0))
        self.bad("median transfer", "pulse", Trace().power(1).send(3, us=3264).power(0))
        self.bad("median transfer", "pulse", Trace().power(1).send(3, us=9000).power(0))
        self.bad("waveform", "pulse",
                 Trace().power(1).send(2, tx=TX.replace("55-55-ad-aa", "aa-ad-55-55")).power(0))

    def test_amplifier_left_on(self):
        self.bad("still powered", "pulse", Trace().power(1).send(3))

    def test_pulse_too_long(self):
        self.bad("on for", "pulse", Trace().pulse(12))
        self.good("pulse", Trace().pulse(12), ms=80)

    def test_transfer_after_power_off(self):
        self.bad("without power", "stop", Trace().pulse(30).send(1, gap=5000))
        # The driver had already decided to send when the stop came
        self.good("stop", Trace().pulse(30).send(1, gap=200))

    def test_stop_close_and_interrupt_end_early(self):
        for mode in ("stop", "close", "interrupt"):
            with self.subTest(mode=mode):
                self.good(mode, Trace().pulse(30))
                self.bad("on for", mode, Trace().pulse(110))
                self.bad("on for", mode, Trace().pulse(3))

    def test_repeat_drops_the_second_pulse_and_rests(self):
        rested = Trace().pulse(30)
        rested.at += 400_000
        self.good("repeat", rested.pulse(30))
        hurried = Trace().pulse(30)
        hurried.at += 50_000
        self.bad("rested", "repeat", hurried.pulse(30))
        self.bad("powered 1 time", "repeat", Trace().pulse(30))

    def test_other_devices_are_ignored(self):
        trace = Trace().send(1, length=4, us=10, spi="spi4.0").power(1, gpio=604)
        self.good("pulse", trace.pulse(3))

    def test_lost_events_and_unfinished_transfers(self):
        self.bad("lost", "pulse", Trace().pulse(3), written=99)
        cut = Trace().pulse(3)
        cut.event(f"spi_transfer_start: spi1.0 9f2b1c3d len=612 tx=[{TX}] rx=[]")
        self.bad("unfinished", "pulse", cut)

    def test_a_log_without_the_trace_header_is_refused(self):
        _, problems = vt.check("", "probe", "spi1.0", 694, None)
        self.assertRegex("\n".join(problems), "no trace header")


if __name__ == "__main__":
    unittest.main()
