#!/usr/bin/env python3
"""Host tests for scripts/jack_test.py: python3 -I scripts/test_jack_test.py"""
import importlib.util
import pathlib
import tempfile
import unittest

spec = importlib.util.spec_from_file_location(
    "jack_test", pathlib.Path(__file__).with_name("jack_test.py"))
jt = importlib.util.module_from_spec(spec)
spec.loader.exec_module(jt)


def node(num, name, cls, **props):
    return {"id": num, "type": "PipeWire:Interface:Node",
            "info": {"props": {"node.name": name, "media.class": cls, **props}}}


def dump(hp=True, default="spk", configured=None, stream_on=None):
    objs = [node(40, "spk", "Audio/Sink", **{"alsa.card_name": "n9-twl5031"}),
            node(41, "mic", "Audio/Source", **{"alsa.card_name": "n9-twl5031"}),
            node(60, "bt", "Audio/Sink")]
    if hp:
        objs.append(node(50, "hp", "Audio/Sink", **{"alsa.card_name": "n9-dac33"}))
    if stream_on:
        objs.append(node(70, "pw-play", "Stream/Output/Audio"))
        objs.append({"id": 80, "type": "PipeWire:Interface:Link",
                     "info": {"output-node-id": 70, "input-node-id": stream_on}})
    meta = [{"subject": 0, "key": "default.audio.sink", "value": {"name": default}}]
    if configured:
        meta.append({"subject": 0, "key": "default.configured.audio.sink",
                     "value": {"name": configured}})
    objs.append({"id": 30, "type": "PipeWire:Interface:Metadata",
                 "props": {"metadata.name": "default"}, "metadata": meta})
    return objs


class Parse(unittest.TestCase):
    def test_plugged(self):
        s = jt.parse(dump(default="hp", stream_on=50))
        self.assertEqual(s["cards"], ["n9-twl5031", "bt", "n9-dac33"])
        self.assertEqual((s["default"], s["stream"]), ("n9-dac33", "n9-dac33"))
        self.assertIsNone(s["configured"])

    def test_configured_and_no_stream(self):
        s = jt.parse(dump(configured="spk"))
        self.assertEqual((s["configured"], s["stream"]), ("spk", None))

    def test_empty(self):
        s = jt.parse([])
        self.assertEqual((s["cards"], s["default"]), ([], None))


class Right(unittest.TestCase):
    def test_states(self):
        self.assertTrue(jt.right(jt.parse(dump(default="hp")), True))
        self.assertTrue(jt.right(jt.parse(dump(hp=False)), False))
        # Offered while nothing is plugged in, or not the default when plugged in.
        self.assertFalse(jt.right(jt.parse(dump()), False))
        self.assertFalse(jt.right(jt.parse(dump()), True))
        self.assertFalse(jt.right(jt.parse(dump(hp=False)), True))

    def test_stream_has_to_follow(self):
        s = jt.parse(dump(default="hp", stream_on=40))
        self.assertFalse(jt.right(s, True, stream=True))
        s = jt.parse(dump(default="hp", stream_on=50))
        self.assertTrue(jt.right(s, True, stream=True))


class Control(unittest.TestCase):
    TEXT = ("numid=9,iface=CARD,name='Headphone Jack'\n"
            "  ; type=BOOLEAN,access=r-------,values=1\n  : values=%s\n")

    def test_values(self):
        self.assertTrue(jt.jack_value(self.TEXT % "on"))
        self.assertFalse(jt.jack_value(self.TEXT % "off"))

    def test_missing(self):
        with self.assertRaises(jt.Failure):
            jt.jack_value("amixer: Cannot find the given element from control hw:1\n")

    def test_card(self):
        text = " 0 [n9twl5031 ]: n9-twl5031 - n9-twl5031\n 1 [n9dac33 ]: n9-dac33 - n9-dac33\n"
        self.assertEqual(jt.card_number(text), 1)
        with self.assertRaises(jt.Failure):
            jt.card_number(text.splitlines()[0])


class Player(unittest.TestCase):
    def test_volume_is_not_saved_for_other_players(self):
        cmd = jt.player_command("0.3", "/tmp/tone.wav")
        self.assertIn("state.restore-props = false", cmd[cmd.index("-P") + 1])
        self.assertEqual(cmd[cmd.index("--volume") + 1], "0.3")


class Injection(unittest.TestCase):
    def test_always_switched_off(self):
        with tempfile.TemporaryDirectory() as d:
            p = pathlib.Path(d)
            for f in ("sw_inject_enable", "jackin_inject"):
                (p / f).write_text("0")
            with self.assertRaises(jt.Failure):
                with jt.Injection(p) as inject:
                    self.assertEqual((p / "sw_inject_enable").read_text(), "1")
                    inject(True)
                    self.assertEqual((p / "jackin_inject").read_text(), "1")
                    raise jt.Failure("x")
            self.assertEqual((p / "sw_inject_enable").read_text(), "0")

    def test_missing(self):
        with self.assertRaises(jt.Failure):
            jt.Injection(pathlib.Path("/nonexistent"))


if __name__ == "__main__":
    unittest.main()
