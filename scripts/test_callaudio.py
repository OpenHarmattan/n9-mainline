"""Host tests for rootfs/callaudio/callaudio.py: python3 -I scripts/test_callaudio.py"""
import importlib.util
import pathlib
import unittest

PATH = pathlib.Path(__file__).resolve().parent.parent / "rootfs/callaudio/callaudio.py"
spec = importlib.util.spec_from_file_location("callaudio", PATH)
callaudio = importlib.util.module_from_spec(spec)
spec.loader.exec_module(callaudio)

CALL, OTHER = "/n900_0/voicecall01", "/n900_0/voicecall02"


class FakeAudio:
    """Does what it is told and writes it down."""

    def __init__(self):
        self.done, self.now, self.plugged, self.alive = [], "Speaker", False, False
        self.refuse = self.lie = self.missing = self.stuck = False

    def set_route(self, name):
        self.done.append(f"route {name}")
        if self.refuse:
            return False
        if not self.lie:
            self.now = name
        return True

    def route(self):
        return self.now

    def headphones(self):
        return self.plugged

    def start(self, sink):
        self.done.append(f"start {sink}")
        if self.missing:
            return False
        self.alive = True
        return True

    def stop(self):
        self.done.append("stop")
        if self.stuck:
            raise OSError
        self.alive = False

    def running(self):
        return self.alive

    def take(self):
        done, self.done = self.done, []
        return done


class Calls(unittest.TestCase):
    def setUp(self):
        self.audio, self.lines = FakeAudio(), []
        self.calls = callaudio.CallAudio(self.audio, self.lines.append)

    def talk(self):
        self.calls.calls_changed({CALL: "active"})
        self.audio.take()

    def test_starts_on_active_not_on_ringing(self):
        self.calls.calls_changed({CALL: "incoming"})
        self.calls.tick()
        self.assertEqual(self.audio.take(), [])
        self.calls.calls_changed({CALL: "active"})
        self.assertEqual(self.audio.take(), ["route Earpiece", "start earpiece"])

    def test_no_route_no_sound(self):
        for flaw in ("refuse", "lie"):
            with self.subTest(flaw):
                self.setUp()
                setattr(self.audio, flaw, True)
                self.calls.calls_changed({CALL: "active"})
                for _ in range(5):
                    self.calls.tick()
                self.assertFalse([d for d in self.audio.take() if d.startswith("start")])

    def test_late_route_still_gives_sound(self):
        self.audio.refuse = True
        self.calls.calls_changed({CALL: "active"})
        self.audio.refuse = False
        self.audio.take()
        self.calls.tick()
        self.assertEqual(self.audio.take(), ["route Earpiece", "start earpiece"])

    def test_route_is_earpiece_even_with_headphones(self):
        self.audio.plugged = True
        self.calls.calls_changed({CALL: "active"})
        self.assertEqual(self.audio.take(), ["route Earpiece", "start headphones"])
        self.assertEqual(self.audio.now, "Earpiece")

    def test_plug_and_unplug(self):
        self.talk()
        for plugged, sink in ((True, "headphones"), (False, "earpiece")):
            self.audio.plugged = plugged
            for _ in range(3):
                self.calls.tick()
            self.assertEqual(self.audio.take(), [f"start {sink}"])

    def test_waiting_and_held_calls(self):
        self.calls.calls_changed({CALL: "active"})
        self.calls.calls_changed({CALL: "active", OTHER: "waiting"})
        self.calls.calls_changed({CALL: "held", OTHER: "active"})
        self.calls.calls_changed({CALL: "held"})
        self.calls.tick()
        self.assertEqual(self.audio.take(), ["route Earpiece", "start earpiece"])

    def test_end_one_call_and_take_the_waiting_one(self):
        """Switching the outputs takes seconds: the second caller must not wait for speaker and back."""
        self.talk()
        self.calls.calls_changed({CALL: "active", OTHER: "waiting"})
        self.calls.calls_changed({OTHER: "waiting"})
        self.calls.tick()
        self.calls.calls_changed({OTHER: "active"})
        for _ in range(5):
            self.calls.tick()
        self.assertEqual(self.audio.take(), [])

    def test_waiting_call_is_not_taken(self):
        for after, states in (("it keeps ringing", {OTHER: "incoming"}), ("it goes away", {})):
            with self.subTest(after):
                self.setUp()
                self.talk()
                self.calls.calls_changed({OTHER: "waiting"})
                self.calls.calls_changed(states)
                for _ in range(5):
                    self.calls.tick()
                self.assertEqual(self.audio.take(), ["stop", "route Speaker"])
                self.assertFalse(self.calls.in_call)

    def test_move_is_tried_again(self):
        self.audio.plugged = True
        self.talk()
        self.audio.plugged, self.audio.missing = False, True
        self.calls.tick()
        self.audio.missing = False
        for _ in range(3):
            self.calls.tick()
        self.assertEqual(self.audio.take(), ["start earpiece", "start earpiece"])

    def test_speaker_comes_back_even_if_stopping_fails(self):
        self.talk()
        self.audio.stuck = True
        with self.assertRaises(OSError):
            self.calls.calls_changed({})
        self.assertEqual(self.audio.take(), ["stop", "route Speaker"])

    def test_ends(self):
        self.talk()
        self.calls.calls_changed({CALL: "disconnected"})
        self.calls.calls_changed({})
        self.calls.tick()
        self.assertEqual(self.audio.take(), ["stop", "route Speaker"])

    def test_ofono_vanishing_stops_everything(self):
        self.talk()
        self.calls.ofono_gone()
        self.calls.ofono_gone()
        self.assertEqual(self.audio.take(), ["stop", "route Speaker"])

    def test_pipe_dies(self):
        self.talk()
        for _ in range(6):
            self.audio.alive = False
            self.calls.tick()
        self.assertEqual(self.audio.take(), ["start earpiece"] * 3)
        self.calls.calls_changed({})
        self.audio.take()
        # the next call starts afresh
        self.calls.calls_changed({CALL: "active"})
        self.audio.alive = False
        self.calls.tick()
        self.assertEqual(self.audio.take(), ["route Earpiece", "start earpiece", "start earpiece"])

    def test_route_stolen(self):
        self.talk()
        self.audio.now = "Speaker"
        self.calls.tick()
        self.assertEqual(self.audio.take(), ["stop", "route Earpiece", "start earpiece"])

    def test_route_stolen_and_not_given_back(self):
        self.talk()
        self.audio.now, self.audio.refuse = "Speaker", True
        self.calls.tick()
        self.calls.tick()
        self.assertEqual(self.audio.take(), ["stop", "route Earpiece", "route Earpiece"])

    def test_log_has_no_call_paths(self):
        self.talk()
        self.calls.calls_changed({})
        self.assertTrue(self.lines)
        self.assertNotIn("voicecall", " ".join(self.lines))


def node(number, name, media, card, device=0):
    return {"id": number, "type": "PipeWire:Interface:Node", "info": {"props": {
        "node.name": name, "media.class": media, "alsa.card_name": card, "card.profile.device": device}}}


def device(route, volume=1.0):
    """As seen on the N9: each output has a card profile and a sink of its own."""
    enum = [{"index": 0, "direction": "Output", "name": "[Out] Earpiece", "profiles": [2], "devices": [0]},
            {"index": 1, "direction": "Input", "name": "[In] Mic", "profiles": [2, 1], "devices": [1]},
            {"index": 2, "direction": "Output", "name": "[Out] Speaker", "profiles": [1], "devices": [2]}]
    now = [dict(r, device=r["devices"][0], props={"mute": False, "channelVolumes": [volume] * 2})
           for r in enum if r["name"] in ("[In] Mic", f"[Out] {route}")]
    return {"id": 41, "type": "PipeWire:Interface:Device", "info": {
        "props": {"alsa.card_name": "n9-twl5031"}, "params": {"EnumRoute": enum, "Route": now}}}


def built_in(route):
    return [node(50, f"alsa_output.{route}", "Audio/Sink", "n9-twl5031", {"Earpiece": 0, "Speaker": 2}[route]),
            node(51, "alsa_input.twl", "Audio/Source", "n9-twl5031", 1)]


class Dump(unittest.TestCase):
    def test_nodes_and_route(self):
        state = callaudio.parse([device("Speaker", 0.064)] + built_in("Speaker"))
        self.assertEqual(state["earpiece"], "alsa_output.Speaker")
        self.assertEqual(state["mic"], "alsa_input.twl")
        self.assertIsNone(state["headphones"])
        self.assertEqual(state["route"], "Speaker")
        self.assertEqual(state["volume"], 0.064)
        self.assertEqual(state["device"], 41)
        self.assertEqual(state["routes"], {"Earpiece": (0, 0, 2), "Speaker": (2, 2, 1)})

    def test_headphones_and_others(self):
        state = callaudio.parse([device("Earpiece")] + built_in("Earpiece") + [
            node(60, "alsa_output.dac33", "Audio/Sink", "n9-dac33"),
            node(61, "bluez_output.x", "Audio/Sink", None),
            {"id": 1, "type": "PipeWire:Interface:Core", "info": None}])
        self.assertEqual(state["headphones"], "alsa_output.dac33")
        self.assertEqual(state["route"], "Earpiece")

    def test_nothing_there(self):
        state = callaudio.parse([])
        self.assertIsNone(state["route"])
        self.assertEqual(state["routes"], {})


class FakePipeWire(callaudio.Audio):
    """PipeWire's side: only a profile brings the other output, its sink comes a little later,
    and WirePlumber sets its own volume when a route becomes active."""

    def __init__(self, works=True, sink_comes=True):
        super().__init__(lambda text: None, sleep=lambda seconds: None)
        self.works, self.sink_comes = works, sink_comes
        self.current, self.sink, self.volume, self.sent = "Speaker", "Speaker", 0.3, []

    def _dump(self):
        dump = [device(self.current, self.volume)] + built_in(self.sink)
        if self.sink_comes:
            self.sink = self.current
        return dump

    def _set_param(self, number, kind, value):
        self.sent.append((number, kind, value))
        if not self.works:
            return
        if kind == "Profile":
            name = {1: "Speaker", 2: "Earpiece"}[value["index"]]
            if name != self.current:
                self.current, self.volume = name, 0.064
        elif {0: "Earpiece", 2: "Speaker"}[value["index"]] == self.current and "props" in value:
            self.volume = value["props"]["channelVolumes"][0]


class Routes(unittest.TestCase):
    def test_earpiece_at_full_software_volume(self):
        audio = FakePipeWire()
        self.assertTrue(audio.set_route("Earpiece"))
        self.assertEqual((audio.route(), audio.volume), ("Earpiece", 1.0))
        self.assertTrue(all(number == 41 and value["save"] is False for number, _, value in audio.sent))

    def test_speaker_keeps_its_own_volume(self):
        audio = FakePipeWire()
        audio.set_route("Earpiece")
        audio.sent.clear()
        self.assertTrue(audio.set_route("Speaker"))
        self.assertFalse(any("props" in value for _, _, value in audio.sent))

    def test_waits_for_the_sink(self):
        self.assertFalse(FakePipeWire(sink_comes=False).set_route("Earpiece"))

    def test_profile_is_back_but_no_route(self):
        """Seen after a call: the speaker's profile and sink are there, but no output route is active.
        Setting that route or the same profile again changes nothing, another profile and back does."""
        audio = FakePipeWire()
        dump = audio._dump
        stuck = [True]

        def without_route():
            if audio.current != "Speaker":
                stuck.clear()
            objects = dump()
            if stuck:
                params = objects[0]["info"]["params"]
                params["Route"] = [r for r in params["Route"] if r["direction"] != "Output"]
            return objects

        audio._dump = without_route
        self.assertTrue(audio.set_route("Speaker"))
        self.assertEqual(audio.route(), "Speaker")

    def test_failure_is_reported(self):
        self.assertFalse(FakePipeWire(works=False).set_route("Earpiece"))
        self.assertFalse(FakePipeWire().set_route("Nonsense"))


class FakeBus:
    """org.ofono with one own modem and one Bluetooth phone, each with a call."""
    DBusException = RuntimeError

    def __init__(self):
        self.on, self.modem_on = {}, True

    def add_signal_receiver(self, handler, name, interface, _bus, path_keyword):
        self.on[name] = handler

    def watch_name_owner(self, _name, handler):
        self.owner = handler

    def get_object(self, _name, path, introspect):
        return path

    def Interface(self, path, _interface):
        bus = self

        class Proxy:
            @staticmethod
            def GetModems():
                return [("/n900_0", {}), ("/hfp/dev_1", {})]

            @staticmethod
            def GetCalls():
                if not bus.modem_on:
                    raise RuntimeError
                return [(path + "/voicecall01", {"State": "active"})]
        return Proxy

    def timeout_add_seconds(self, _seconds, handler):
        self.timer = handler
        return 1


class OfonoSide(unittest.TestCase):
    def setUp(self):
        self.bus, self.audio = FakeBus(), FakeAudio()
        self.logic = callaudio.CallAudio(self.audio, lambda text: None)
        self.ofono = callaudio.Ofono(self.bus, self.bus, self.bus, self.logic)

    def test_a_call(self):
        self.bus.on["CallAdded"](CALL, {"State": "incoming"}, path="/n900_0")
        self.assertFalse(self.logic.in_call)
        self.bus.on["PropertyChanged"]("LineIdentification", "", path=CALL)
        self.bus.on["PropertyChanged"]("State", "active", path=CALL)
        self.assertTrue(self.logic.in_call and self.bus.timer())
        self.bus.on["CallRemoved"](CALL, path="/n900_0")
        self.assertFalse(self.logic.in_call or self.bus.timer())

    def test_an_error_does_not_end_the_supervision(self):
        self.bus.owner(":1.5")
        self.audio.route = lambda: 1 / 0
        self.assertTrue(self.bus.timer())

    def test_calls_of_bluetooth_phones_do_not_count(self):
        self.bus.on["CallAdded"]("/hfp/dev_1/voicecall01", {"State": "active"}, path="/hfp/dev_1")
        self.bus.on["PropertyChanged"]("State", "active", path="/hfp/dev_1/voicecall01")
        self.assertEqual(self.audio.done, [])

    def test_started_during_a_call(self):
        self.bus.owner(":1.5")
        self.assertEqual(self.ofono.calls, {"/n900_0/voicecall01": "active"})
        self.assertTrue(self.logic.in_call)

    def test_modem_still_off(self):
        self.bus.modem_on = False
        self.bus.owner(":1.5")
        self.assertFalse(self.logic.in_call)

    def test_ofono_dies(self):
        self.bus.owner(":1.5")
        self.bus.owner("")
        self.assertEqual(self.audio.done[-2:], ["stop", "route Speaker"])


if __name__ == "__main__":
    unittest.main()
