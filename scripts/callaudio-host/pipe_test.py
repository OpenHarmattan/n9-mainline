"""n9-callpipe end to end on this computer, about 15 s: a fake modem, and a PipeWire and WirePlumber
of its own (own runtime directory, no hardware), whose sink plays into its microphone.
Nothing is heard. Logs stay in the directory it prints. Usage: pipe_test.py TEST_PIPE_BINARY [move|right]

Without "move": a whole call, checked by counts and levels. With it: the sink of a running call
disappears, as headphones do, and the sound is then moved to another one. With "right": the
tone is only in the right microphone, which is dull on the N9, and must not be sent."""
import json
import os
import pathlib
import re
import subprocess
import sys
import tempfile
import time

NODE = """{{ factory = adapter args = {{
    factory.name = support.null-audio-sink node.name = {} media.class = {}
    audio.position = [ FL FR ] object.linger = true }} }}
"""


def move_checks(run, pipe):
    """The stream must wait for its sink in silence, and follow only an explicit move."""
    def playing_to():
        lines = run("pw-link", "-l").splitlines()
        out = [i for i, line in enumerate(lines) if line.startswith("n9-call-playback:")]
        return {lines[i + 1].split("|->")[1].split(":")[0].strip() for i in out if "|->" in lines[i + 1]}

    dump = json.loads(run("pw-dump"))
    ids = {o["info"]["props"].get("node.name"): o["id"] for o in dump if o["type"].endswith(":Node")}
    seen = [playing_to()]
    run("pw-cli", "destroy", str(ids["fake-phones"]))
    time.sleep(1.5)
    seen.append(playing_to())
    pipe.stdin.write(b"sink fake-ear\n")
    pipe.stdin.flush()
    time.sleep(1)
    seen.append(playing_to())
    time.sleep(2.5)  # now at 16 kHz, with new streams
    seen.append(playing_to())
    print("playing to:", seen)
    return {
        "starts in the headphones": seen[0] == {"fake-phones"},
        "headphones gone: silence, not another output": seen[1] == set(),
        "moved on request": seen[2] == {"fake-ear"},
        "still there after a rate change": seen[3] == {"fake-ear"},
    }


def main(binary, mode=""):
    move, right = mode == "move", mode == "right"
    tmp = pathlib.Path(tempfile.mkdtemp(prefix="callpipe-"))
    print("logs:", tmp)
    conf = tmp / "config/pipewire/pipewire.conf.d"
    conf.mkdir(parents=True)
    (conf / "node.conf").write_text("context.objects = [" + NODE.format("fake-ear", "Audio/Sink")
                                    + NODE.format("fake-phones", "Audio/Sink")
                                    + NODE.format("fake-mic", "Audio/Source/Virtual") + "]")
    env = {k: v for k, v in os.environ.items() if k not in ("PIPEWIRE_REMOTE", "DBUS_SESSION_BUS_ADDRESS")}
    env.update(XDG_RUNTIME_DIR=str(tmp), PIPEWIRE_RUNTIME_DIR=str(tmp),
               XDG_CONFIG_HOME=str(tmp / "config"), XDG_STATE_HOME=str(tmp / "state"))
    servers = []

    def start(name, cmd):
        with open(tmp / f"{name}.log", "w") as log:
            return subprocess.Popen(cmd, env=env, stdin=subprocess.PIPE, stdout=log, stderr=log)

    def run(*cmd):
        return subprocess.run(cmd, env=env, stdout=subprocess.PIPE, text=True, check=True).stdout

    checks = {}
    try:
        servers.append(start("pipewire", ["pipewire"]))
        time.sleep(0.5)
        servers.append(start("wireplumber", ["wireplumber", "-p", "policy"]))
        time.sleep(1)
        for side in ("FR",) if right else ("FL", "FR"):
            run("pw-link", f"fake-ear:monitor_{side}", f"fake-mic:input_{side}")
        pipe = start("callpipe", [binary, "--sink", "fake-phones" if move else "fake-ear", "--source", "fake-mic"])
        servers.append(pipe)
        time.sleep(2)
        links = run("pw-link", "-l")
        if move:
            checks = move_checks(run, pipe)
        code = pipe.wait(timeout=30)
    finally:
        for server in reversed(servers):
            if server.poll() is None:
                server.terminate()
                server.wait(timeout=5)

    text = (tmp / "callpipe.log").read_text()
    print("\n".join(line for line in text.splitlines() if not line.startswith("cmtspeech: ")))
    rows = [json.loads(line) for line in text.splitlines() if line.startswith("{")]
    end = rows[-1]
    peaks = [int(p) for p in re.findall(r"uplink peak at \d+ kHz: (\d+)", text)]
    checks["exit code 0"] = code == 0 and end["state"] == "ended"
    if not move:
        checks.update({
            "both streams were linked": "n9-call-playback" in links and "n9-call-capture" in links,
            "every downlink frame arrived": end["dl"] == 500,
            "uplink keeps pace": end["ul"] >= 495 and not end["ul_failed"],
            "delay stays bounded": max(row["fill_ms"] for row in rows) <= 100,
            "few gaps": end["dl_silent"] <= 20 and end["ul_silent"] <= 40,
            "8 and 16 kHz were used": {row["rate"] for row in rows[:-1]} == {8000, 16000},
            **({"the right microphone is not sent": peaks == [0, 0]} if right else
               {"the tone came back, limited": len(peaks) == 2 and all(20000 <= p <= 23200 for p in peaks)}),
        })
    for name, good in checks.items():
        print("ok  " if good else "FAIL", name)
    return 0 if all(checks.values()) else 1


if __name__ == "__main__":
    sys.exit(main(*sys.argv[1:3]))
