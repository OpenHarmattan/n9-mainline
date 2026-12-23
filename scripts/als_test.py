#!/usr/bin/env python3
"""Phone side of scripts/als-test.sh: the N9's light and proximity sensor (tsl2772, IIO).

Switches both events off when it ends, also if the SSH connection drops.
"""
import fcntl
import os
import select
import signal
import struct
import subprocess
import sys
import time
from pathlib import Path

IIO_GET_EVENT_FD = 0x80046990
SLAVE = "1-0039"


def find():
    for d in Path("/sys/bus/i2c/devices", SLAVE).glob("iio:device*"):
        return d
    sys.exit(f"no IIO device on {SLAVE}")


def rd(name):
    return (DEV / name).read_text().strip()


def wr(name, value):
    (DEV / name).write_text(str(value))


LUX, CH0, CH1 = "in_illuminance0_input", "in_intensity0_raw", "in_intensity1_raw"
GAIN, PROX = "in_intensity0_calibscale", "in_proximity0_raw"
EV = "events/in_proximity0_thresh_"
EV_ENABLE = (EV + "either_en", "events/in_intensity0_thresh_either_en")


def events_off():
    for name in EV_ENABLE:
        try:
            if rd(name) != "0":
                wr(name, 0)
        except OSError as err:
            print("events off:", err, file=sys.stderr)


def pm():
    return Path("/sys/bus/i2c/devices", SLAVE, "power/runtime_status").read_text().strip()


def countdown(text):
    print(f"\n>>> {text}", flush=True)
    time.sleep(3)


def phases(steps, seconds, sample):
    result = []
    for text in steps:
        countdown(text)
        values = []
        end = time.monotonic() + seconds
        while time.monotonic() < end:
            row = sample()
            values.append(row[0])
            print("   ", *row, flush=True)
            time.sleep(0.4)
        result.append((text, min(values), sorted(values)[len(values) // 2], max(values)))
    print("\nmin / median / max")
    for text, low, mid, high in result:
        print(f"{low:6} {mid:6} {high:6}  {text}")


def info():
    print("name", rd("name"), "driver", os.readlink(f"/sys/bus/i2c/devices/{SLAVE}/driver"))
    for name in ("in_illuminance0_lux_table", "in_intensity0_integration_time", GAIN, LUX, CH0,
                 CH1, PROX):
        print(name, rd(name))
    start = time.monotonic()
    for _ in range(20):
        rd(LUX), rd(PROX)
    print(f"20 fast reads of each: ok, {time.monotonic() - start:.2f} s")


def light():
    print("lux, ch0, ch1, gain")
    phases(["COVER the top of the front glass with your hand", "UNCOVER: normal room light",
            "Hold it CLOSE TO A LAMP", "COVER it again"], 5,
           lambda: (int(rd(LUX)), rd(CH0), rd(CH1), rd(GAIN)))


def prox():
    print("proximity, lux")
    phases(["Nothing near the front glass", "Hand about 10 cm above the top", "Hand at 5 cm",
            "Hand at 2 cm", "Hand TOUCHING the glass", "No hand, a LAMP close to the glass"], 4,
           lambda: (int(rd(PROX)), rd(LUX)))


def bright():
    print("lux, ch0, ch1, gain, proximity")
    phases(["TORCH (a phone's flash LED) shining at the top of the glass from about 20 cm",
            "Same torch, SLOWLY closer to about 5 cm", "Torch OFF, nothing near"], 5,
           lambda: (int(rd(LUX)), rd(CH0), rd(CH1), rd(GAIN), rd(PROX)))


def event(near, far):
    """The chip reports values outside a window, so move the window after each event."""
    fd = os.open(f"/dev/{DEV.name}", os.O_RDONLY)
    buf = bytearray(4)
    fcntl.ioctl(fd, IIO_GET_EVENT_FD, buf)
    evfd = struct.unpack("i", buf)[0]

    def window(is_near):
        wr(EV + "falling_value", far if is_near else 0)
        wr(EV + "rising_value", 65535 if is_near else near)

    state, seen = False, []
    window(state)
    wr(EV_ENABLE[0], 1)
    print("\n>>> For 20 s: move your hand to the glass and away again, a few times", flush=True)
    end = time.monotonic() + 20
    while (left := end - time.monotonic()) > 0:
        if not select.select([evfd], [], [], left)[0]:
            break
        os.read(evfd, 16)
        value = int(rd(PROX))
        new = True if value > near else False if value < far else state
        if new != state:
            state = new
            seen.append(state)
            print("   ", "NEAR" if state else "FAR", value, flush=True)
        window(state)
    print(f"near {seen.count(True)}, far {seen.count(False)}")
    if not (True in seen and False in seen):
        sys.exit("FAIL: near and far events expected")


def suspended_within(seconds):
    start = time.monotonic()
    while time.monotonic() - start < seconds:
        if pm() == "suspended":
            return time.monotonic() - start
        time.sleep(0.1)
    sys.exit(f"FAIL: still {pm()} after {seconds} s")


def idle():
    rd(LUX)
    print("after a read:", pm())
    print(f"suspended after {suspended_within(5):.1f} s")
    wr(EV + "falling_value", 0)
    wr(EV + "rising_value", 65535)
    wr(EV_ENABLE[0], 1)
    time.sleep(5)
    print("event enabled, 5 s later:", pm())
    if pm() != "active":
        sys.exit("FAIL: must stay active")
    wr(EV_ENABLE[0], 0)
    print(f"event disabled, suspended after {suspended_within(5):.1f} s")


def reload():
    global DEV
    for armed in (False, True):
        if armed:
            wr(EV_ENABLE[0], 1)
        subprocess.run(["modprobe", "-r", "tsl2772"], check=True)
        subprocess.run(["modprobe", "tsl2772"], check=True)
        time.sleep(1)
        DEV = find()
        print("reloaded", "with an event armed" if armed else "idle", "- lux", rd(LUX), "proximity",
              rd(PROX), f"- suspended after {suspended_within(5):.1f} s")


def stop(*_):
    sys.exit("interrupted")


for sig in (signal.SIGHUP, signal.SIGTERM, signal.SIGINT):
    signal.signal(sig, stop)
DEV = find()
MODES = {"info": info, "light": light, "prox": prox, "bright": bright, "event": event, "idle": idle,
         "reload": reload}
try:
    MODES[sys.argv[1]](*map(int, sys.argv[2:]))
finally:
    events_off()
