"""Make the walk-run's three sounds: two notes up, two notes down, and three to finish.

Usage:
    python tools/make_run_notes.py [FOLDER]

Each is a soft mallet note, worked out here rather than recorded, so there's nothing to
license. The files go to ios/BHealthy/Sounds unless another folder is given, and always
come out the same.
"""

from __future__ import annotations

import math
import struct
import sys
import wave
from pathlib import Path

SOUNDS = Path(__file__).resolve().parent.parent / "ios" / "BHealthy" / "Sounds"
RATE = 22_050
C5, E5, G5 = 523.25, 659.25, 783.99

# Each sound's notes, with when they start and how long the last one rings, in seconds.
NOTES = {
    "run-jog.wav": ([(C5, 0.0), (G5, 0.18)], 0.9),
    "run-walk.wav": ([(G5, 0.0), (C5, 0.18)], 0.9),
    "run-done.wav": ([(C5, 0.0), (E5, 0.16), (G5, 0.32)], 1.2),
}


def mallet(pitch: float, after: float) -> float:
    """One note, `after` seconds from being struck."""
    if after < 0:
        return 0.0
    attack = min(1.0, after / 0.004)
    body = math.sin(2 * math.pi * pitch * after) * math.exp(-5.5 * after)
    # The knock of the mallet: high, and gone at once.
    knock = 0.35 * math.sin(2 * math.pi * 4 * pitch * after) * math.exp(-28 * after)
    return attack * (body + knock)


def samples(notes: list[tuple[float, float]], length: float) -> list[int]:
    count = round(RATE * length)
    raw = [sum(mallet(pitch, i / RATE - start) for pitch, start in notes) for i in range(count)]
    # The last 60 ms fade out, so nothing clicks.
    fade = round(RATE * 0.06)
    raw = [value * min(1.0, (count - 1 - i) / fade) for i, value in enumerate(raw)]
    loudest = max(abs(value) for value in raw)
    return [round(value / loudest * 0.85 * 32_767) for value in raw]


def make(folder: Path) -> list[Path]:
    folder.mkdir(parents=True, exist_ok=True)
    made = []
    for name, (notes, length) in NOTES.items():
        path = folder / name
        with wave.open(str(path), "wb") as file:
            file.setnchannels(1)
            file.setsampwidth(2)
            file.setframerate(RATE)
            values = samples(notes, length)
            file.writeframes(struct.pack(f"<{len(values)}h", *values))
        made.append(path)
    return made


if __name__ == "__main__":
    for sound in make(Path(sys.argv[1]) if len(sys.argv) > 1 else SOUNDS):
        print(f"{sound} ({sound.stat().st_size:,} bytes)")
