#!/usr/bin/env python3
"""n9-callaudio: sound for phone calls on the N9. Started and stopped with ofono.service, as root.

Follows the calls in oFono. While one is active or held, the built-in card plays through the
earpiece and n9-callpipe, as user n9, carries the sound between the modem and PipeWire.
If the earpiece cannot be selected there is no sound: never the loudspeaker. The built-in card is
set to the earpiece even while headphones are used, so that pulling them out is safe.

The log holds call states and counts, no numbers or names, and never sound.
Option --speaker: only select the loudspeaker again, for ExecStopPost.
"""
import json
import os
import pwd
import re
import signal
import subprocess
import sys
import time

USER = "n9"
BUILT_IN, HEADPHONES = "n9-twl5031", "n9-dac33"     # ALSA card names
PIPE = "/usr/local/libexec/n9-callpipe"
MODEM = "/n900_"                                    # Bluetooth phones are in oFono too
RESTARTS = 3
GRACE = 2           # ticks that the sound stays after the last call while another one waits
SETTLE = 0.2        # seconds between two looks at a route that is being set
LOOKS = 12


class CallAudio:
    """Decides what plays where. `audio` does it: Audio below, or a fake in the tests."""

    def __init__(self, audio, log):
        self.audio, self.log = audio, log
        self.in_call = self.playing = self.gave_up = False
        self.sink, self.restarts, self.ending = None, 0, 0

    def calls_changed(self, states):
        """States by call, all calls that exist."""
        wanted = any(state in ("active", "held") for state in states.values())
        if wanted and not self.in_call:
            self.log("call: sound on")
            self.in_call, self.gave_up, self.restarts = True, False, 0
            self._connect()
        elif not wanted and self.in_call:
            if any(state != "disconnected" for state in states.values()):
                # Another call waits and may be taken next. Outputs take seconds to switch.
                self.ending = self.ending or GRACE
            else:
                self._end()
        if wanted:
            self.ending = 0

    def _end(self):
        self.log("call: sound off")
        self.in_call, self.ending = False, 0
        try:
            self._silence()
        finally:
            self.audio.set_route("Speaker")

    def ofono_gone(self):
        self.calls_changed({})

    def tick(self):
        """Once a second during a call."""
        if self.ending:
            self.ending -= 1
            if not self.ending:
                self._end()
            return
        if not self.in_call or self.gave_up:
            return
        if self.audio.route() != "Earpiece":
            if self.playing:
                self.log("the earpiece is no longer selected")
                self._silence()
            self._connect()
        elif not self.playing:
            self._connect()
        elif not self.audio.running():
            self.restarts += 1
            if self.restarts > RESTARTS:
                self.log("the pipe keeps ending, giving up for this call")
                self.playing, self.gave_up = False, True
                return
            self.log("the pipe ended, starting it again")
            self._play()
        elif self._best_sink() != self.sink:
            self._play()

    def _best_sink(self):
        return "headphones" if self.audio.headphones() else "earpiece"

    def _connect(self):
        if not self.audio.set_route("Earpiece") or self.audio.route() != "Earpiece":
            self.log("cannot select the earpiece: no sound")
            return
        self._play()

    def _play(self):
        """Start, or move a running call to another sink. tick() tries again what fails."""
        sink = self._best_sink()
        self.log(f"sound to the {sink}")
        if self.audio.start(sink):
            self.sink, self.playing = sink, True
        else:
            self.sink = None

    def _silence(self):
        if self.playing:
            self.audio.stop()
        self.playing = False


def parse(objects):
    """What matters in the output of pw-dump."""
    state = {"earpiece": None, "headphones": None, "mic": None, "device": None, "route": None,
             "volume": None, "routes": {}, "sink_device": None}
    for obj in objects:
        info = obj.get("info") or {}
        props = info.get("props") or {}
        kind, card, media = obj["type"].rpartition(":")[2], props.get("alsa.card_name"), props.get("media.class")
        if kind == "Node" and media == "Audio/Sink" and card in (BUILT_IN, HEADPHONES):
            state["earpiece" if card == BUILT_IN else "headphones"] = props.get("node.name")
            if card == BUILT_IN:
                state["sink_device"] = props.get("card.profile.device")
        elif kind == "Node" and media == "Audio/Source" and card == BUILT_IN:
            state["mic"] = props.get("node.name")
        elif kind == "Device" and card == BUILT_IN:
            state["device"] = obj["id"]
            params = info.get("params") or {}
            for route in params.get("EnumRoute") or []:
                if route["direction"] == "Output" and route.get("devices") and route.get("profiles"):
                    state["routes"][_short(route)] = (route["index"], route["devices"][0], route["profiles"][0])
            for route in params.get("Route") or []:
                if route["direction"] == "Output":
                    state["route"] = _short(route)
                    state["volume"] = min((route.get("props") or {}).get("channelVolumes") or [0])
    return state


def _short(route):
    return re.sub(r"^\[\w+\] ", "", route["name"])


class Audio:
    """PipeWire and n9-callpipe."""

    def __init__(self, log, sleep=time.sleep):
        self.log, self.sleep = log, sleep
        self.pipe, self.seen, self.seen_at = None, None, 0

    def set_route(self, name):
        """True once the built-in card uses this output. Speaker and earpiece exclude each other in
        the UCM file, so each has a card profile with a sink of its own. The earpiece gets full software volume,
        its level is in the UCM file. WirePlumber sets a volume of its own right after a change,
        so it counts only when seen twice. The speaker keeps what WirePlumber restores."""
        good = 0
        for look in range(LOOKS):
            state = self._state(fresh=True)
            if name not in state["routes"]:
                return False
            index, device, profile = state["routes"][name]
            if state["route"] != name:
                good = 0
                if look % 4 == 0:
                    self._set_param(state["device"], "Profile", {"index": profile, "save": False})
                elif look % 4 == 3 and state["route"] is None and state["sink_device"] == device:
                    # PipeWire can get stuck with the profile and its sink there, but no route.
                    # Only another profile helps, the next look comes back from it.
                    for _index, _device, other in state["routes"].values():
                        if other != profile:
                            self._set_param(state["device"], "Profile", {"index": other, "save": False})
                            break
            elif state["sink_device"] != device:
                good = 0        # its sink is not there yet
            elif name == "Earpiece" and state["volume"] < 0.99:
                good = 0
                self._set_param(state["device"], "Route", {
                    "index": index, "device": device, "save": False,
                    "props": {"mute": False, "channelVolumes": [1.0, 1.0]}})
            else:
                good += 1
                if good == 2:
                    return True
            self.sleep(SETTLE)
        return False

    def route(self):
        return self._state()["route"]

    def headphones(self):
        return self._state()["headphones"] is not None

    def start(self, sink):
        """False if there is nothing to play to. A pipe that ends is noticed by running()."""
        state = self._state()
        node = state[sink]
        if not node or not state["mic"]:
            self.log("no such sound device")
            return False
        if self.running():
            try:
                self.pipe.stdin.write(f"sink {node}\n".encode())
                self.pipe.stdin.flush()
            except OSError:
                pass    # it just ended, tick() sees to it
            return True
        self.pipe = self._as_user([PIPE, "--sink", node, "--source", state["mic"]], stdin=subprocess.PIPE)
        return True

    def stop(self):
        if not self.pipe:
            return
        self.pipe.terminate()       # it closes the speech link, within a second
        try:
            code = self.pipe.wait(timeout=3)
        except subprocess.TimeoutExpired:
            self.pipe.kill()
            code = self.pipe.wait()
        try:
            self.pipe.stdin.close()
        except OSError:
            pass    # a command that it never read
        self.pipe = None
        self.log(f"n9-callpipe exit code {code}")

    def running(self):
        return self.pipe is not None and self.pipe.poll() is None

    def _state(self, fresh=False):
        if fresh or not self.seen or time.monotonic() - self.seen_at > 0.5:
            try:
                self.seen = parse(self._dump())
            except (OSError, ValueError, LookupError, subprocess.SubprocessError) as err:
                self.log(f"no state from PipeWire ({type(err).__name__})")
                self.seen = parse([])
            self.seen_at = time.monotonic()
        return self.seen

    def _as_user(self, cmd, **more):
        user = pwd.getpwnam(USER)
        env = {"PATH": "/usr/bin:/bin", "HOME": user.pw_dir, "XDG_RUNTIME_DIR": f"/run/user/{user.pw_uid}"}
        if "CMTSPEECHDEBUG" in os.environ:
            env["CMTSPEECHDEBUG"] = os.environ["CMTSPEECHDEBUG"]
        return subprocess.Popen(cmd, user=user.pw_uid, group=user.pw_gid, env=env, cwd="/",
                                extra_groups=os.getgrouplist(USER, user.pw_gid), **more)

    def _run(self, cmd):
        with self._as_user(cmd, stdout=subprocess.PIPE) as proc:
            try:
                out = proc.communicate(timeout=5)[0]
            except subprocess.TimeoutExpired:
                proc.kill()
                raise
        if proc.returncode:
            raise subprocess.CalledProcessError(proc.returncode, cmd)
        return out

    def _dump(self):
        return json.loads(self._run(["pw-dump"]))

    def _set_param(self, number, kind, value):
        try:
            self._run(["pw-cli", "set-param", str(number), kind, json.dumps(value)])
        except (OSError, subprocess.SubprocessError) as err:
            self.log(f"set-param failed ({type(err).__name__})")


class Ofono:
    """Keeps the calls of the N9's own modem, and tells CallAudio when they change."""

    def __init__(self, bus, glib, dbus, audio):
        self.bus, self.glib, self.dbus, self.audio = bus, glib, dbus, audio
        self.calls, self.timer = {}, None
        for handler, name, interface in ((self._added, "CallAdded", "VoiceCallManager"),
                                         (self._removed, "CallRemoved", "VoiceCallManager"),
                                         (self._property, "PropertyChanged", "VoiceCall")):
            bus.add_signal_receiver(handler, name, f"org.ofono.{interface}", "org.ofono", path_keyword="path")
        bus.watch_name_owner("org.ofono", self._owner)

    def _owner(self, owner):
        self.calls.clear()
        if not owner:
            self._changed()
            return
        try:
            for modem in self._calls_of("/", "Manager", "GetModems"):
                if modem.startswith(MODEM):
                    for path, props in self._calls_of(modem, "VoiceCallManager", "GetCalls").items():
                        self.calls[path] = str(props["State"])
        except self.dbus.DBusException:
            pass    # no voice calls yet: the modem is off
        self._changed()

    def _calls_of(self, path, interface, method):
        proxy = self.dbus.Interface(self.bus.get_object("org.ofono", path, introspect=False), f"org.ofono.{interface}")
        return {str(p): props for p, props in getattr(proxy, method)()}

    def _added(self, call, props, path):
        if path.startswith(MODEM):
            self.calls[str(call)] = str(props.get("State", ""))
            self._changed()

    def _removed(self, call, path):
        if self.calls.pop(str(call), None) is not None:
            self._changed()

    def _property(self, name, value, path):
        if name == "State" and path in self.calls:
            self.calls[path] = str(value)
            self._changed()

    def _changed(self):
        self.audio.calls_changed(self.calls)
        if self.audio.in_call and self.timer is None:
            self.timer = self.glib.timeout_add_seconds(1, self._tick)

    def _tick(self):
        if not self.audio.in_call:
            self.timer = None
            return False
        try:
            self.audio.tick()
        except Exception as err:    # the next tick may work, and must come
            log(f"error in a call ({type(err).__name__})")
        return True


def log(text):
    print(text, flush=True)


def main():
    if sys.argv[1:] == ["--speaker"]:
        return 0 if Audio(log).set_route("Speaker") else 1
    import dbus
    from dbus.mainloop.glib import DBusGMainLoop
    from gi.repository import GLib

    DBusGMainLoop(set_as_default=True)
    loop, audio = GLib.MainLoop(), CallAudio(Audio(log), log)
    for number in (signal.SIGTERM, signal.SIGINT):
        GLib.unix_signal_add(GLib.PRIORITY_HIGH, number, loop.quit)
    ofono = Ofono(dbus.SystemBus(), GLib, dbus, audio)
    try:
        loop.run()
    finally:
        ofono.audio.ofono_gone()
    return 0


if __name__ == "__main__":
    sys.exit(main())
