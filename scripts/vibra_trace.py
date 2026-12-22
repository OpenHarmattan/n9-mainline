"""Summarize one serialized stream of N9 FF_CUSTOM events from a JSON array."""
import argparse
import json
from pathlib import Path
import re


def integer(record, key, low, high=None):
    value = record.get(key)
    if type(value) is not int or value < low or (high is not None and value > high):
        raise ValueError(f"invalid {key}")
    return value


def transport(record):
    rate = integer(record, "rate_hz", 1, 750000)
    bits = integer(record, "word_bits", 32, 32)
    replay = integer(record, "replay_ms", 1, 65535)
    data = record.get("data_hex")
    if not isinstance(data, str) or not re.fullmatch(r"[a-fA-F0-9]{1,2048}", data):
        raise ValueError("expected hex data up to 1024 bytes")
    if len(data) % 8:
        raise ValueError("partial 32-bit word")
    words = len(data) // 8
    # Nokia truncates each buffer to whole ms for replay accounting.
    accounted_ms = words * bits * 1000 // rate
    if not accounted_ms:
        raise ValueError("buffer shorter than one nominal millisecond")
    return dict(rate_hz=rate, word_bits=bits, words=words, replay_ms=replay,
                nominal_us=words * bits * 1000000 / rate, accounted_ms=accounted_ms)


def summarize(records):
    if not isinstance(records, list):
        raise ValueError("expected a JSON array")
    uploads, plays = [], []
    last_time = 0
    start = None
    pending = False
    for index, record in enumerate(records):
        if not isinstance(record, dict):
            raise ValueError(f"expected object at index {index}")
        now = integer(record, "time_us", last_time)
        last_time = now
        event = record.get("event")
        if event == "upload" and start is None and not pending:
            uploads.append(dict(time_us=now, **transport(record)))
            pending = True
        elif event == "start" and uploads and start is None:
            start = now
            pending = False
        elif event == "stop" and start is not None:
            previous = plays[-1] if plays else None
            plays.append(dict(upload_index=len(uploads) - 1, start_us=start, stop_us=now,
                              start_to_stop_us=now - start,
                              start_interval_us=start - previous["start_us"] if previous else None,
                              since_stop_us=start - previous["stop_us"] if previous else None))
            start = None
        else:
            raise ValueError(f"unexpected event at index {index}")
    if not plays or start is not None or pending:
        raise ValueError("incomplete upload/start/stop sequence")
    return dict(usable=True, uploads=uploads, plays=plays, waveform=None)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("capture", type=Path)
    args = parser.parse_args()
    try:
        report = summarize(json.loads(args.capture.read_text(encoding="utf-8")))
    except (OSError, ValueError) as error:
        print(json.dumps(dict(usable=False, error=str(error))))
        return 1
    print(json.dumps(report, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
