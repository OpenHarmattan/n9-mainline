"""Tests for audio_tool: python3 -I scripts/test_audio_tool.py -v."""
import importlib.util
from pathlib import Path
import sys
import unittest

sys.dont_write_bytecode = True
_spec = importlib.util.spec_from_file_location("audio_tool", Path(__file__).with_name("audio_tool.py"))
t = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(t)


class AudioTest(unittest.TestCase):
    def test_level(self):
        r = t.analyse(t.tone(1000, 2, -20, "both"))
        self.assertEqual((r["rate"], round(r["seconds"], 2)), (48000, 2.0))
        for ch in (0, 1):
            self.assertAlmostEqual(r["peak_dbfs"][ch], -20, delta=0.2)
            self.assertAlmostEqual(r["rms_dbfs"][ch], -23.0, delta=0.4)

    def test_one_channel(self):
        r = t.analyse(t.tone(440, 1, -20, "left"))
        self.assertGreater(r["peak_dbfs"][0], -21)
        self.assertEqual(r["peak_dbfs"][1], float("-inf"))

    def test_fades(self):
        d = t.tone(1000, 1, 0, "both")[44:]
        self.assertEqual((d[:4], d[-4:]), (b"\0" * 4, b"\0" * 4))

    def test_silence_and_dc(self):
        r = t.analyse(t.tone(1000, 1, float("-inf"), "both"))
        self.assertEqual((r["rms_dbfs"], r["dc"]), ([float("-inf")] * 2, [0, 0]))


if __name__ == "__main__":
    unittest.main()
