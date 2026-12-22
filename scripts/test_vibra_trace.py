"""Synthetic N9 force-feedback captures. No phone or sample files needed."""
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest


UPLOAD = dict(event="upload", time_us=0, rate_hz=750000, word_bits=32,
              data_hex="01234567" * 24, replay_ms=3)
START = dict(event="start", time_us=100)
STOP = dict(event="stop", time_us=5100)


class TraceTests(unittest.TestCase):
    def parse(self, records, valid=True):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "trace.json"
            path.write_text(json.dumps(records))
            result = subprocess.run(
                [sys.executable, "-I", Path(__file__).with_name("vibra_trace.py"), path],
                capture_output=True, text=True)
        self.assertEqual(result.returncode, 0 if valid else 1, result.stderr)
        report = json.loads(result.stdout)
        self.assertIs(report["usable"], valid)
        return report

    def test_nominal_transfer_separate_from_request_and_events(self):
        report = self.parse([UPLOAD, START, STOP])
        transport, = report["uploads"]
        self.assertEqual(transport["nominal_us"], 1024)
        self.assertEqual(transport["words"], 24)
        self.assertEqual(transport["replay_ms"], 3)
        self.assertEqual(report["plays"][0]["start_to_stop_us"], 5000)
        self.assertIsNone(report["waveform"])
        self.assertNotIn(UPLOAD["data_hex"], json.dumps(report))

    def test_repeat_and_reupload(self):
        report = self.parse([UPLOAD, START, STOP, dict(START, time_us=8100),
                             dict(STOP, time_us=9900), dict(UPLOAD, time_us=10000),
                             dict(START, time_us=11000), dict(STOP, time_us=15000)])
        self.assertEqual(report["plays"][1]["start_interval_us"], 8000)
        self.assertEqual(report["plays"][1]["since_stop_us"], 3000)
        self.assertEqual(report["plays"][2]["upload_index"], 1)

    def test_bad_upload(self):
        for fields in [dict(data_hex=s) for s in ("xyz!", "a", "", "ab" * 98,
                                                  "ab" * 1028, "ff" * 92)] + [
                dict(word_bits=16), dict(rate_hz=0), dict(replay_ms=True)]:
            with self.subTest(fields=list(fields)):
                self.parse([UPLOAD | fields, START, STOP], valid=False)

    def test_incomplete_or_ambiguous(self):
        for records in ([], [UPLOAD], [START, STOP], [UPLOAD, START],
                        [UPLOAD, START, START, STOP], [UPLOAD, STOP],
                        [UPLOAD, START, dict(STOP, time_us=99)],
                        [UPLOAD, START, STOP, UPLOAD | dict(time_us=6000)]):
            with self.subTest(events=[r["event"] for r in records]):
                self.parse(records, valid=False)


if __name__ == "__main__":
    unittest.main()
