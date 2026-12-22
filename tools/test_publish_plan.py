"""Tests for publish_plan.py: a good plan arrives whole, and a bad one never does.

Run from the repo root:
    python -m pytest tools
"""

from __future__ import annotations

import copy
import json
import os
import subprocess
import sys
from pathlib import Path
from typing import Any

import pytest

import publish_plan
import validate_plan

SAMPLE_PATH = Path(__file__).resolve().parent.parent / "samples" / "sample-plan.json"
SAMPLE = validate_plan.load_plan(SAMPLE_PATH)


@pytest.fixture
def folder(tmp_path: Path) -> Path:
    path = tmp_path / "published"
    path.mkdir()
    return path


@pytest.fixture
def write(tmp_path: Path):
    def _write(plan: dict[str, Any]) -> Path:
        path = tmp_path / "edited.json"
        path.write_text(json.dumps(plan), encoding="utf-8")
        return path

    return _write


def renamed_id(plan: dict[str, Any], old: str, new: str) -> dict[str, Any]:
    text = json.dumps(plan).replace(f'"{old}"', f'"{new}"')
    return json.loads(text)


def test_a_first_plan_is_copied_byte_for_byte(folder: Path) -> None:
    assert publish_plan.publish(SAMPLE_PATH, folder) == 0
    assert (folder / "plan.json").read_bytes() == SAMPLE_PATH.read_bytes()
    assert [p.name for p in folder.iterdir()] == ["plan.json"]


def test_publishing_the_same_file_again_leaves_it_alone(folder: Path, capsys: pytest.CaptureFixture[str]) -> None:
    publish_plan.publish(SAMPLE_PATH, folder)
    before = (folder / "plan.json").stat().st_mtime_ns
    assert publish_plan.publish(SAMPLE_PATH, folder) == 0
    assert (folder / "plan.json").stat().st_mtime_ns == before
    assert "already published" in capsys.readouterr().out


def test_a_plan_that_fails_is_not_published(folder: Path, write, capsys: pytest.CaptureFixture[str]) -> None:
    publish_plan.publish(SAMPLE_PATH, folder)
    broken = copy.deepcopy(SAMPLE)
    broken["workouts"][0]["blocks"][0]["slots"][0]["exercise"] = "no-such-lift"
    assert publish_plan.publish(write(broken), folder) == 1
    assert (folder / "plan.json").read_bytes() == SAMPLE_PATH.read_bytes()
    assert "no-such-lift" in capsys.readouterr().out


def test_a_changed_id_stops_until_it_is_meant(folder: Path, write, capsys: pytest.CaptureFixture[str]) -> None:
    publish_plan.publish(SAMPLE_PATH, folder)
    moved = renamed_id(SAMPLE, "goblet-squat", "goblet-squat-2")
    # Capitals and spaces don't hide that it's the same exercise.
    exercise = next(e for e in moved["exercises"] if e["id"] == "goblet-squat-2")
    exercise["name"] = exercise["name"].upper() + " "
    source = write(moved)
    assert publish_plan.publish(source, folder) == 1
    assert "goblet-squat -> goblet-squat-2" in capsys.readouterr().out
    assert (folder / "plan.json").read_bytes() == SAMPLE_PATH.read_bytes()
    assert publish_plan.publish(source, folder, allow_new_ids=True) == 0
    assert (folder / "plan.json").read_bytes() == source.read_bytes()


def test_what_changes_is_listed(folder: Path, write, capsys: pytest.CaptureFixture[str]) -> None:
    publish_plan.publish(SAMPLE_PATH, folder)
    new = copy.deepcopy(SAMPLE)
    blocks = new["workouts"][0]["blocks"]
    blocks[0], blocks[1] = blocks[1], blocks[0]
    new["exercises"][0]["name"] += " (new name)"
    assert publish_plan.publish(write(new), folder) == 0
    out = capsys.readouterr().out
    assert f"workouts changed: {new['workouts'][0]['name']}\n" in out
    assert "(new name)" in out
    assert "added" not in out and "dropped" not in out


def test_a_swap_that_fails_leaves_the_old_plan_and_no_partial_file(
    folder: Path, write, monkeypatch: pytest.MonkeyPatch
) -> None:
    publish_plan.publish(SAMPLE_PATH, folder)
    new = copy.deepcopy(SAMPLE)
    new["name"] = "Another plan"

    def refuse(*_: object) -> None:
        raise PermissionError("the file is in use")

    monkeypatch.setattr(os, "replace", refuse)
    assert publish_plan.publish(write(new), folder) == 2
    assert (folder / "plan.json").read_bytes() == SAMPLE_PATH.read_bytes()
    assert [p.name for p in folder.iterdir()] == ["plan.json"]


def test_a_folder_with_anything_else_in_it_is_refused(folder: Path, capsys: pytest.CaptureFixture[str]) -> None:
    (folder / "workout-log.csv").write_text("private", encoding="utf-8")
    assert publish_plan.publish(SAMPLE_PATH, folder) == 2
    assert not (folder / "plan.json").exists()
    assert "workout-log.csv" in capsys.readouterr().out


def test_a_broken_published_plan_can_be_replaced(folder: Path) -> None:
    (folder / "plan.json").write_text("{", encoding="utf-8")
    assert publish_plan.publish(SAMPLE_PATH, folder) == 0
    assert (folder / "plan.json").read_bytes() == SAMPLE_PATH.read_bytes()


def test_it_runs_from_the_command_line_in_isolated_mode(folder: Path) -> None:
    tool = Path(publish_plan.__file__)
    run = subprocess.run(
        [sys.executable, "-I", str(tool), str(SAMPLE_PATH), str(folder)], capture_output=True, text=True, cwd=folder.parent
    )
    assert run.returncode == 0, run.stderr
    assert (folder / "plan.json").read_bytes() == SAMPLE_PATH.read_bytes()


def test_a_missing_folder_or_plan_says_so(tmp_path: Path, folder: Path) -> None:
    assert publish_plan.publish(SAMPLE_PATH, tmp_path / "nowhere") == 2
    assert publish_plan.publish(tmp_path / "nothing.json", folder) == 2
