#!/usr/bin/env python3
"""Generate quiet test tones and analyse PCM WAV recordings on the host."""
import argparse
import io
import json
import math
import struct
import sys
import wave
from pathlib import Path

RATE = 48000
FULL_SCALE = 32768


def tone(freq: int, seconds: float, dbfs: float, channel: str) -> bytes:
    """Return a stereo 16-bit WAV with 50 ms fades, at the requested peak level."""
    if not 0 < freq < RATE / 2 or not math.isfinite(seconds) or seconds <= 0:
        raise ValueError("frequency and duration must be positive and within range")
    if math.isnan(dbfs) or dbfs > 0 or channel not in ("both", "left", "right"):
        raise ValueError("level must be <= 0 dBFS and channel must be both, left or right")
    frames = round(seconds * RATE)
    if frames < 2:
        raise ValueError("duration is too short")
    amplitude = (FULL_SCALE - 1) * 10 ** (dbfs / 20)
    fade = min(round(0.05 * RATE), (frames - 1) / 2)
    samples = bytearray()
    for i in range(frames):
        envelope = min(1.0, i / fade, (frames - 1 - i) / fade)
        sample = round(amplitude * envelope * math.sin(2 * math.pi * freq * i / RATE))
        left = sample if channel != "right" else 0
        right = sample if channel != "left" else 0
        samples.extend(struct.pack("<hh", left, right))
    result = io.BytesIO()
    with wave.open(result, "wb") as wav:
        wav.setparams((2, 2, RATE, frames, "NONE", "not compressed"))
        wav.writeframes(samples)
    return result.getvalue()


def dbfs(value: float) -> float:
    return 20 * math.log10(value / FULL_SCALE) if value else float("-inf")


def analyse(wav: bytes) -> dict:
    """Return levels in dBFS and mean sample values as fractions of full scale."""
    with wave.open(io.BytesIO(wav), "rb") as source:
        channels, width, rate, frames, _, _ = source.getparams()
        if width != 2 or frames == 0:
            raise ValueError("expected a non-empty 16-bit PCM WAV")
        data = source.readframes(frames)
    if len(data) != frames * channels * width:
        raise ValueError("truncated WAV")
    sums = [0] * channels
    squares = [0] * channels
    peaks = [0] * channels
    for frame in struct.iter_unpack("<" + "h" * channels, data):
        for ch, sample in enumerate(frame):
            sums[ch] += sample
            squares[ch] += sample * sample
            peaks[ch] = max(peaks[ch], abs(sample))
    return {
        "rate": rate,
        "seconds": frames / rate,
        "rms_dbfs": [dbfs(math.sqrt(value / frames)) for value in squares],
        "peak_dbfs": [dbfs(value) for value in peaks],
        "dc": [value / frames / FULL_SCALE for value in sums],
    }


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="command", required=True)
    play = sub.add_parser("tone")
    play.add_argument("freq", type=int)
    play.add_argument("seconds", type=float)
    play.add_argument("dbfs", type=float)
    play.add_argument("channel", choices=("both", "left", "right"))
    inspect = sub.add_parser("analyse")
    inspect.add_argument("file", type=Path)
    args = parser.parse_args()
    if args.command == "tone":
        sys.stdout.buffer.write(tone(args.freq, args.seconds, args.dbfs, args.channel))
    else:
        print(json.dumps(analyse(args.file.read_bytes()), indent=2))


if __name__ == "__main__":
    main()
