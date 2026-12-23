"""Phone side of scripts/jack-test.sh, run as root through SSH. Modes in that file."""
import array
import json
import math
import os
import pathlib
import re
import signal
import subprocess
import sys
import tempfile
import time
import wave

HEADPHONES, SPEAKER = "n9-dac33", "n9-twl5031"
LIMIT = 3.0  # seconds for PipeWire to follow the jack
AS_USER = ["runuser", "-u", "n9", "--", "env", "XDG_RUNTIME_DIR=/run/user/1000"]


class Failure(Exception):
    pass


def parse(objects):
    """What pw-dump says: sinks by ALSA card name (else node name), defaults, the stream's sink."""
    sinks, streams, links, meta = {}, [], [], {}
    for obj in objects:
        info = obj.get("info") or {}
        props = info.get("props") or {}
        kind = obj["type"].rpartition(":")[2]
        if kind == "Node" and props.get("media.class") == "Audio/Sink":
            name = props.get("node.name")
            sinks[obj["id"]] = (name, props.get("alsa.card_name", name))
        elif kind == "Node" and props.get("media.class") == "Stream/Output/Audio":
            streams.append(obj["id"])
        elif kind == "Link":
            links.append((info.get("output-node-id"), info.get("input-node-id")))
        elif kind == "Metadata" and (obj.get("props") or {}).get("metadata.name") == "default":
            for entry in obj.get("metadata") or []:
                meta[entry["key"]] = (entry.get("value") or {}).get("name")
    cards = dict(sinks.values())
    default = meta.get("default.audio.sink")
    return {
        "cards": [card for _, card in sinks.values()],
        "default": cards.get(default, default),
        "configured": meta.get("default.configured.audio.sink"),
        "stream": next((sinks[i][1] for o, i in links if o in streams and i in sinks), None),
    }


def right(state, plugged, stream=False):
    want = HEADPHONES if plugged else SPEAKER
    return ((HEADPHONES in state["cards"]) == plugged and state["default"] == want
            and (not stream or state["stream"] == want))


def card_number(text):
    match = re.search(rf"^\s*(\d+) .* - {HEADPHONES}\s*$", text, re.M)
    if not match:
        raise Failure(f"no ALSA card {HEADPHONES}")
    return int(match[1])


def jack_value(text):
    match = re.search(r": values=(on|off)", text)
    if not match:
        raise Failure(f"no 'Headphone Jack' control: {text.strip()}")
    return match[1] == "on"


class Injection:
    """Simulated plug through debugfs; always hands the jack back to the real line."""

    def __init__(self, path):
        self.path = path
        if not (path / "sw_inject_enable").exists():
            raise Failure(f"no jack injection in {path}")

    def __enter__(self):
        (self.path / "sw_inject_enable").write_text("1")
        return lambda plugged: (self.path / "jackin_inject").write_text(str(int(plugged)))

    def __exit__(self, *exc):
        (self.path / "sw_inject_enable").write_text("0")


def run(cmd):
    done = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, check=False)
    return done.stdout


def card():
    return card_number(pathlib.Path("/proc/asound/cards").read_text())


def jack(num):
    return jack_value(run(["amixer", "-c", str(num), "cget", "iface=CARD,name=Headphone Jack"]))


def snapshot():
    done = subprocess.run(AS_USER + ["pw-dump"], stdout=subprocess.PIPE, check=True)
    return parse(json.loads(done.stdout))


def show(num):
    state = snapshot()
    print(f"jack {'in' if jack(num) else 'out'}  default={state['default']}  sinks={state['cards']}  "
          f"stream={state['stream']}  saved choice={state['configured']}")
    for line in pathlib.Path("/sys/kernel/debug/gpio").read_text().splitlines():
        if "|hp-det" in line or "tvout_en" in line:
            print("  ", line.strip())
    return state


def wait_right(plugged, stream=False, limit=LIMIT):
    start = time.monotonic()
    while True:
        state = snapshot()
        took = time.monotonic() - start
        if right(state, plugged, stream):
            print(f"  {'headphones' if plugged else 'speaker'} after at most {took:.1f} s")
            return
        if took > limit:
            raise Failure(f"still wrong after {took:.1f} s: {state}")


def inject_mode(num):
    if jack(num):
        raise Failure("pull the headphones out first")
    if show(num)["configured"]:
        raise Failure("a saved default sink overrides the priorities")
    print("out")
    wait_right(False)
    with Injection(pathlib.Path(f"/sys/kernel/debug/sound/card{num}/Headphone_Jack")) as inject:
        for plugged in (True, False):
            print("in" if plugged else "out")
            inject(plugged)
            wait_right(plugged)
        for last in (True, False):
            # The driver's debounce allows one report per 200 ms at most.
            print("10 fast changes, ending", "in" if last else "out")
            for i in range(10):
                inject((i % 2 == 1) == last)
                time.sleep(0.2)
            wait_right(last)
            time.sleep(1)  # and it stays that way
            wait_right(last)
    if jack(num):
        raise Failure("the jack did not return to the real state")


def stress_mode(num):
    """Out-and-in and in-and-out at gaps the driver can report (200 ms debounce)."""
    if jack(num):
        raise Failure("pull the headphones out first")
    stuck, slow, total = 0, 0, 0
    end = time.monotonic() + 55
    with Injection(pathlib.Path(f"/sys/kernel/debug/sound/card{num}/Headphone_Jack")) as inject:
        while time.monotonic() < end:
            for gap in (0.2, 0.35, 0.6):
                for last in (True, False):
                    inject(last)
                    wait_right(last, limit=8)
                    inject(not last)
                    time.sleep(gap)
                    inject(last)
                    total += 1
                    time.sleep(1.5)
                    if right(snapshot(), last):
                        continue
                    time.sleep(3)
                    if right(snapshot(), last):
                        slow += 1
                        print(f"gap {gap} ending {'in' if last else 'out'}: slow")
                        continue
                    stuck += 1
                    print(f"gap {gap} ending {'in' if last else 'out'}: STUCK")
                    inject(not last)
                    time.sleep(2)
    print(f"{total} trials: {stuck} stuck, {slow} slower than 1.5 s")
    if stuck:
        raise Failure("the outputs do not always follow the jack")


def rebind_mode(num):
    before = jack(num)
    driver = pathlib.Path("/sys/bus/platform/drivers/nokia-n9-headphones")
    interrupts = pathlib.Path("/proc/interrupts")
    for i in range(3):
        (driver / "unbind").write_text("sound-dac33")
        if "hp-det" in interrupts.read_text():
            raise Failure("the interrupt is still there without the card")
        (driver / "bind").write_text("sound-dac33")
        time.sleep(1)
        num = card()
        if jack(num) != before or interrupts.read_text().count("hp-det") != 1:
            raise Failure("wrong jack state or interrupt after rebinding")
        print(f"round {i + 1}: jack {'in' if before else 'out'}")
    wait_right(before)


def player_command(volume, tone):
    """WirePlumber would otherwise save the volume for everything that plays music."""
    return AS_USER + ["pw-play", "-P", "{ state.restore-props = false }", "--volume", volume, str(tone)]


def write_tone(path, seconds):
    frames = array.array("h")
    for i in range(480):  # ten periods of 1 kHz
        frames.extend([int(3277 * math.sin(2 * math.pi * i / 48))] * 2)
    with wave.open(str(path), "wb") as out:
        out.setparams((2, 2, 48000, 0, "NONE", ""))
        out.writeframes(frames.tobytes() * (100 * seconds))


def plug_mode(num):
    if jack(num):
        raise Failure("pull the headphones out first")
    if show(num)["configured"]:
        raise Failure("a saved default sink overrides the priorities")
    with tempfile.TemporaryDirectory(prefix="n9-jack.") as tmp:
        os.chmod(tmp, 0o755)
        tone = pathlib.Path(tmp, "tone.wav")
        write_tone(tone, 60)
        player = subprocess.Popen(player_command("0.3", tone))
        try:
            time.sleep(2)
            wait_right(False, stream=True)
            for plugged in (True, False, True):
                ask_plug(num, plugged)
                wait_right(plugged, stream=True)
                time.sleep(3)
                if player.poll() is not None:
                    raise Failure("playback stopped")
                wait_right(plugged, stream=True)
        finally:
            player.terminate()
            player.wait()


def ask_plug(num, plugged):
    print(">>> PLUG IN now" if plugged else ">>> PULL OUT now", flush=True)
    deadline = time.monotonic() + 15
    while jack(num) != plugged:
        if time.monotonic() > deadline:
            raise Failure("the jack did not change within 15 s")
        time.sleep(0.1)


def bt_mode(num):
    mac = sys.argv[2]
    sink = "bluez_output." + mac.replace(":", "_")

    def stays_on_bt(seconds):
        end = time.monotonic() + seconds
        while time.monotonic() < end:
            state = snapshot()
            if not (state["default"] or "").startswith(sink) or not (state["stream"] or "").startswith(sink):
                raise Failure(f"the sound left the Bluetooth speaker: {state}")

    if not jack(num):
        ask_plug(num, True)
    print("connecting", mac)
    print(run(["timeout", "25", "bluetoothctl", "connect", mac]).strip().splitlines()[-1])
    try:
        deadline = time.monotonic() + 10
        while not (snapshot()["default"] or "").startswith(sink):
            if time.monotonic() > deadline:
                raise Failure(f"the Bluetooth speaker is not the default: {snapshot()}")
        run(AS_USER + ["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", "0.15"])
        with tempfile.TemporaryDirectory(prefix="n9-jack.") as tmp:
            os.chmod(tmp, 0o755)
            tone = pathlib.Path(tmp, "tone.wav")
            write_tone(tone, 60)
            player = subprocess.Popen(player_command("0.5", tone))
            try:
                time.sleep(2)
                print("headphones in, speaker connected")
                stays_on_bt(3)
                for plugged in (False, True):
                    ask_plug(num, plugged)
                    stays_on_bt(4)
                    print("  still on the Bluetooth speaker")
                print("disconnecting the speaker")
                run(["timeout", "15", "bluetoothctl", "disconnect", mac])
                wait_right(True, stream=True)
                time.sleep(3)
                if player.poll() is not None:
                    raise Failure("playback stopped")
            finally:
                player.terminate()
                player.wait()
    finally:
        run(["timeout", "15", "bluetoothctl", "disconnect", mac])


def main():
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(143))
    signal.signal(signal.SIGHUP, lambda *_: sys.exit(129))
    try:
        num = card()
        {"state": show, "inject": inject_mode, "rebind": rebind_mode, "stress": stress_mode,
         "plug": plug_mode, "bt": bt_mode}[sys.argv[1]](num)
    except Failure as err:
        sys.exit(f"FAIL: {err}")


if __name__ == "__main__":
    main()
