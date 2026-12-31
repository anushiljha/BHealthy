"""Tests for make_run_notes.py: the sounds in the app are the ones it makes."""

from __future__ import annotations

import wave
from pathlib import Path

import pytest

import make_run_notes


@pytest.mark.parametrize("name", make_run_notes.NOTES)
def test_the_apps_sounds_are_current(name: str, tmp_path: Path) -> None:
    make_run_notes.make(tmp_path)
    with wave.open(str(tmp_path / name)) as made, wave.open(str(make_run_notes.SOUNDS / name)) as kept:
        assert made.getparams() == kept.getparams()
        new = memoryview(made.readframes(made.getnframes())).cast("h")
        old = memoryview(kept.readframes(kept.getnframes())).cast("h")
    # Another computer's sine can differ in the last digit.
    assert max(abs(a - b) for a, b in zip(new, old)) <= 1


def test_they_start_and_end_quietly_and_stay_short() -> None:
    for notes, length in make_run_notes.NOTES.values():
        values = make_run_notes.samples(notes, length)
        assert values[0] == 0 and values[-1] == 0
        assert max(map(abs, values)) < 32_767
        assert length < 30  # The longest a notification sound may be.
