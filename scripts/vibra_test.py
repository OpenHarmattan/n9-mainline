"""Play bounded test pulses on the Nokia N9 vibrator, and check their traces.

On the phone:  vibra_test.py play MODE [--ms N]         (needs python3-evdev)
On the host:   vibra_test.py check MODE --spi spi1.0 --gpio 694 [--ms N] TRACE
scripts/vibra-test.sh runs both.
"""
import argparse
import json
import os
import re
import signal
import statistics
import sys
import time

NAME = "Nokia N9 vibrator"
MODES = ("probe", "timing", "pulse", "stop", "close", "interrupt", "repeat")
# The driver's own limit is 1 s, and a jiffy is 10 ms
MIN_MS, MAX_MS = 10, 1000
PULSE_MS = 20       # about the stock key feedback
TIMING_MS = 300     # with the amplifier off
REPEAT_MS = 200
# These effects are cut short after CUT_MS
LONG_MS, CUT_MS = 800, 200

CYCLE_BYTES = 612
CYCLE_US = 6528
# Start of the waveform as the CPU stores it: words 0xaaaaaaaa, 0xaaad5555
WAVE_START = "aa-aa-aa-aa-55-55-ad-aa"
# A stop may come after the driver decided to send another cycle
LATE_START_US = 1000


class TestError(Exception):
    pass


def find(evdev):
    found = []
    for path in evdev.list_devices():
        device = evdev.InputDevice(path)
        if device.name == NAME:
            found.append(device)
        else:
            device.close()
    if len(found) == 1:
        return found[0]
    for device in found:
        device.close()
    raise TestError(f"several '{NAME}' devices" if found else f"no '{NAME}' device")


def length_ms(mode, ms):
    if ms is None:
        ms = {"timing": TIMING_MS, "pulse": PULSE_MS, "repeat": REPEAT_MS}.get(mode, LONG_MS)
    if not MIN_MS <= ms <= MAX_MS:
        raise TestError(f"{ms} ms is outside {MIN_MS} to {MAX_MS} ms")
    return ms


def play(evdev, mode, ms):
    ms = length_ms(mode, ms)
    device = find(evdev)
    effect = None
    ev_ff = evdev.ecodes.EV_FF
    try:
        if evdev.ecodes.FF_RUMBLE not in device.capabilities().get(ev_ff, []):
            raise TestError(f"{device.path} has no FF_RUMBLE")
        print(f"{device.path}: {device.name}", flush=True)
        if mode == "probe":
            return
        ff = evdev.ff
        rumble = ff.EffectType(ff_rumble_effect=ff.Rumble(0xffff, 0))
        effect = device.upload_effect(ff.Effect(evdev.ecodes.FF_RUMBLE, -1, 0, ff.Trigger(0, 0),
                                                ff.Replay(ms, 0), rumble))
        device.write(ev_ff, effect, 1)
        if mode in ("stop", "close", "interrupt"):
            time.sleep(CUT_MS / 1000)
            if mode == "interrupt":
                os.kill(os.getpid(), signal.SIGKILL)
            if mode == "close":
                effect = None   # leave both to the kernel
            return
        # Let the effect end by itself
        time.sleep((ms + 50) / 1000)
        if mode == "repeat":
            # Still resting, so the driver must drop this one
            device.write(ev_ff, effect, 1)
            time.sleep((ms + 50) / 1000)
            time.sleep((ms + 100) / 1000)
            device.write(ev_ff, effect, 1)
            time.sleep((ms + 50) / 1000)
    finally:
        try:
            if effect is not None:
                try:
                    device.write(ev_ff, effect, 0)
                finally:
                    device.erase_effect(effect)
        finally:
            device.close()


def spread(values):
    return {"min": min(values), "median": round(statistics.median(values)), "max": max(values)}


def check(text, mode, spi, gpio, ms):
    """Compare a trace with what the mode should do. Returns the figures and the problems."""
    problems = []
    header = re.search(r"entries-in-buffer/entries-written: (\d+)/(\d+)", text)
    if not header:
        problems.append("no trace header")
    elif header[1] != header[2]:
        problems.append(f"events lost: kept {header[1]} of {header[2]}")

    transfers, gaps, spans = [], [], []     # microseconds
    begun = on_since = off_at = last_stop = None
    for match in re.finditer(r"\s(\d+)\.(\d{6}): (\w+): (.*)", text):
        now = int(match[1]) * 1_000_000 + int(match[2])
        event, rest = match[3], match[4]
        if event == "gpio_value" and rest.split()[:2] == [str(gpio), "set"]:
            if rest.split()[2] == "1":
                if on_since is None:
                    on_since, last_stop = now, None
            elif on_since is not None:
                spans.append((on_since, now))
                on_since, off_at = None, now
        elif event == "spi_transfer_start" and rest.startswith(spi + " "):
            begun = now
            length = re.search(r"len=(\d+)", rest)[1]
            if int(length) != CYCLE_BYTES:
                problems.append(f"transfer of {length} bytes")
            if f"tx=[{WAVE_START}" not in rest:
                problems.append("unexpected waveform")
            if mode != "timing" and on_since is None and (
                    off_at is None or now - off_at > LATE_START_US):
                problems.append("transfer without power")
            if last_stop is not None:
                gaps.append(now - last_stop)
        elif event == "spi_transfer_stop" and rest.startswith(spi + " "):
            if begun is not None:
                transfers.append(now - begun)
            begun, last_stop = None, now
    if begun is not None:
        problems.append("unfinished transfer")
    if on_since is not None:
        problems.append("amplifier still powered at the end")

    on_ms = [round((off - on) / 1000, 1) for on, off in spans]
    report = {"transfers": len(transfers), "on_ms": on_ms}
    if transfers:
        report["transfer_us"] = spread(transfers)
        if not 0.98 * CYCLE_US <= report["transfer_us"]["median"] <= 1.1 * CYCLE_US:
            problems.append(f"median transfer {report['transfer_us']['median']} us, "
                            f"expected about {CYCLE_US}")
    if gaps:
        report["gap_us"] = spread(gaps)

    expected = {"probe": 0, "timing": 0, "repeat": 2}.get(mode, 1)
    powered = len(spans) + (on_since is not None)
    if powered != expected:
        problems.append(f"amplifier powered {powered} time(s), expected {expected}")
    if mode == "probe":
        if transfers or begun is not None:
            problems.append("transfers during probe")
    elif len(transfers) < (20 if mode == "timing" else 1):
        problems.append(f"only {len(transfers)} transfers")
    if mode == "pulse":
        low, high = 0, length_ms(mode, ms) + 40
    else:
        low, high = CUT_MS - 50, CUT_MS + 100
    for value in on_ms:
        if not low <= value <= high:
            problems.append(f"amplifier on for {value} ms, expected {low} to {high}")
    for (on, off), (again, _) in zip(spans, spans[1:]):
        if again - off < off - on:
            problems.append(f"rested only {(again - off) / 1000} ms after {(off - on) / 1000} ms")
    return report, list(dict.fromkeys(problems))


def main():
    parser = argparse.ArgumentParser()
    commands = parser.add_subparsers(dest="command", required=True)
    for name in ("play", "check"):
        command = commands.add_parser(name)
        command.add_argument("mode", choices=MODES)
        command.add_argument("--ms", type=int)
        if name == "check":
            command.add_argument("--spi", required=True)
            command.add_argument("--gpio", type=int, required=True)
            command.add_argument("trace")
    args = parser.parse_args()
    if args.ms is not None and args.mode != "pulse":
        parser.error("--ms is only for pulse")
    try:
        if args.command == "check":
            with open(args.trace, encoding="utf-8") as trace:
                report, problems = check(trace.read(), args.mode, args.spi, args.gpio, args.ms)
            print(json.dumps({**report, "problems": problems}, indent=1))
            return 1 if problems else 0
        import evdev    # only on the phone
        for number in (signal.SIGHUP, signal.SIGINT, signal.SIGTERM):
            signal.signal(number, lambda received, _: sys.exit(128 + received))
        # Not caught: if anything hangs, the kernel closes the device
        signal.alarm(10)
        play(evdev, args.mode, args.ms)
    except TestError as error:
        print(error, file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
