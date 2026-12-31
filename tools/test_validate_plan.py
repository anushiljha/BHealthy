"""Tests for validate_plan.py: the sample passes, and each kind of mistake fails.

Run from the repo root:
    python -m pytest tools
"""

from __future__ import annotations

import copy
import json
from pathlib import Path
from typing import Any

import pytest

import validate_plan

ROOT = Path(__file__).resolve().parent.parent
SAMPLE_PATH = ROOT / "samples" / "sample-plan.json"
SCHEMA = validate_plan.load_schema()
SAMPLE = validate_plan.load_plan(SAMPLE_PATH)


@pytest.fixture
def plan() -> dict[str, Any]:
    return copy.deepcopy(SAMPLE)


def errors_for(plan: dict[str, Any]) -> list[str]:
    return validate_plan.validate(plan, SCHEMA).errors


def first_slot(plan: dict[str, Any]) -> dict[str, Any]:
    return plan["workouts"][0]["blocks"][0]["slots"][0]


def test_sample_plan_is_clean() -> None:
    report = validate_plan.validate(SAMPLE, SCHEMA)
    assert report.errors == []
    assert report.warnings == []


def test_sample_matches_the_markdown_version() -> None:
    markdown = (ROOT / "samples" / "sample-plan.md").read_text(encoding="utf-8")
    names = {e["id"]: e["name"] for e in SAMPLE["exercises"]}
    for workout in SAMPLE["workouts"]:
        for block in workout["blocks"]:
            for slot in block["slots"]:
                assert slot["cue"].rstrip(".") in markdown, slot["exercise"]
    assert len(names) == len(SAMPLE["exercises"])


def test_unknown_key_fails(plan: dict[str, Any]) -> None:
    first_slot(plan)["repz"] = 10
    assert any("'repz' was unexpected" in e for e in errors_for(plan))


def test_missing_exercise_fails(plan: dict[str, Any]) -> None:
    first_slot(plan)["exercise"] = "barbell-back-sqat"
    assert any("'barbell-back-sqat' is not an exercise id" in e for e in errors_for(plan))


def test_missing_swap_fails(plan: dict[str, Any]) -> None:
    first_slot(plan)["swaps"] = ["front-squat"]
    assert any("'front-squat' is not an exercise id" in e for e in errors_for(plan))


def test_exercise_as_its_own_swap_fails(plan: dict[str, Any]) -> None:
    first_slot(plan)["swaps"] = ["barbell-back-squat"]
    assert any("its own swap" in e for e in errors_for(plan))


def test_min_above_max_fails(plan: dict[str, Any]) -> None:
    first_slot(plan)["reps"] = [8, 6]
    assert any("min above its max" in e for e in errors_for(plan))


@pytest.mark.parametrize("targets", [{}, {"reps": 8, "seconds": 30}])
def test_slot_needs_exactly_one_target(plan: dict[str, Any], targets: dict[str, int]) -> None:
    slot = first_slot(plan)
    del slot["reps"]
    slot.update(targets)
    assert any("exactly one target" in e for e in errors_for(plan))


def test_number_out_of_range_fails(plan: dict[str, Any]) -> None:
    first_slot(plan)["sets"] = 40
    assert any("whole number from 1 to 10" in e for e in errors_for(plan))


def test_whole_number_must_be_written_as_one(plan: dict[str, Any]) -> None:
    first_slot(plan)["sets"] = 3.0
    assert any("whole number from 1 to 10" in e for e in errors_for(plan))


def test_bad_id_fails(plan: dict[str, Any]) -> None:
    plan["exercises"][0]["id"] = "Barbell Back Squat"
    assert errors_for(plan)


def test_duplicate_id_fails(plan: dict[str, Any]) -> None:
    plan["exercises"].append(copy.deepcopy(plan["exercises"][0]))
    assert any("is used twice" in e for e in errors_for(plan))


def test_two_default_gyms_fail(plan: dict[str, Any]) -> None:
    plan["gyms"][1]["default"] = True
    assert any("exactly one gym" in e for e in errors_for(plan))


def test_substitute_for_a_workout_outside_the_rotation_fails(plan: dict[str, Any]) -> None:
    plan["gyms"][1]["substitutes"]["d"] = "backup"
    assert any("'d' is not a workout in any rotation" in e for e in errors_for(plan))


def test_overlapping_calendar_fails(plan: dict[str, Any]) -> None:
    plan["weeks"]["calendar"].append({"weeks": [1, 2], "type": "normal"})
    assert any("week 1 is already in calendar[0]" in e for e in errors_for(plan))


def test_week_type_kept_for_weeks_picked_by_hand(plan: dict[str, Any]) -> None:
    plan["weeks"]["types"].append({"id": "lighter", "name": "Lighter week", "rir": [3, 4], "rir_overrides_slots": True, "max_sets": 2})
    report = validate_plan.validate(plan, SCHEMA)
    assert report.errors == []
    assert report.warnings == []


def test_drop_sets_on_bodyweight_fail(plan: dict[str, Any]) -> None:
    plank = next(e for e in plan["exercises"] if e["id"] == "plank")
    plank["drop_sets"] = True
    assert any("can't have drop sets" in e for e in errors_for(plan))


def test_drop_sets_need_reps(plan: dict[str, Any]) -> None:
    carry = next(e for e in plan["exercises"] if e["id"] == "farmer-carry")
    carry["drop_sets"] = True
    assert any("must count reps" in e for e in errors_for(plan))


def test_unused_exercise_only_warns(plan: dict[str, Any]) -> None:
    plan["exercises"].append({"id": "front-squat", "name": "Front squat", "load": "total"})
    report = validate_plan.validate(plan, SCHEMA)
    assert report.errors == []
    assert any("'front-squat' is never used" in w for w in report.warnings)


def test_loaded_with_is_optional(plan: dict[str, Any]) -> None:
    for exercise in plan["exercises"]:
        exercise.pop("loaded_with", None)
    assert errors_for(plan) == []


def test_unknown_loaded_with_fails(plan: dict[str, Any]) -> None:
    plan["exercises"][0]["loaded_with"] = "barbell"
    assert len(errors_for(plan)) == 1


def test_weekly_target_is_optional(plan: dict[str, Any]) -> None:
    del plan["weekly_target"]
    plan["spec_version"] = "1.0"
    assert errors_for(plan) == []


@pytest.mark.parametrize("target", [{"floor": 0, "full": 3}, {"floor": 2, "full": 7}, {"floor": 2}])
def test_weekly_target_out_of_shape_fails(plan: dict[str, Any], target: dict[str, int]) -> None:
    plan["weekly_target"] = target
    assert errors_for(plan)


def test_weekly_floor_above_full_fails(plan: dict[str, Any]) -> None:
    plan["weekly_target"] = {"floor": 3, "full": 2}
    assert errors_for(plan) == ["$.weekly_target: floor 3 is above full 2"]


def test_broken_walk_runs_fail(plan: dict[str, Any]) -> None:
    good = plan["walk_run"]["stages"]
    plan["walk_run"]["stages"] = [good[0], {**good[1], "id": good[0]["id"]}]
    assert errors_for(plan) == ["$.walk_run.stages[1].id: 'run-1' is used twice"]
    plan["walk_run"]["stages"] = [{"id": "run-1", "rounds": 5, "jog_seconds": 60}]
    assert errors_for(plan) == ["$.walk_run.stages[0]: more than one round needs walk_seconds between them"]
    plan["walk_run"]["stages"] = []
    assert len(errors_for(plan)) == 1
    plan["walk_run"]["stages"] = [{**good[0], "jog_seconds": 0}]
    assert len(errors_for(plan)) == 1
    plan["walk_run"]["stages"] = good
    del plan["walk_run"]["runs_per_stage"]
    assert len(errors_for(plan)) == 1


def test_broken_routines_fail(plan: dict[str, Any]) -> None:
    moves = plan["routine"]["moves"]
    plan["routine"]["moves"] = [{**moves[2], "hold": {"seconds": 30, "times": 0}}]
    assert len(errors_for(plan)) == 1
    plan["routine"]["moves"] = []
    assert len(errors_for(plan)) == 1
    plan["routine"]["moves"] = [{"dose": "10"}]
    assert len(errors_for(plan)) == 1


def test_a_plan_without_a_routine_is_fine(plan: dict[str, Any]) -> None:
    del plan["routine"]
    assert errors_for(plan) == []


def test_a_plan_without_a_walk_run_is_fine(plan: dict[str, Any]) -> None:
    del plan["walk_run"]
    assert errors_for(plan) == []


def test_newer_spec_version_fails(plan: dict[str, Any]) -> None:
    plan["spec_version"] = "2.0"
    assert errors_for(plan)


@pytest.mark.parametrize(
    ("text", "message"),
    [
        ('{"name": "a", "name": "b"}', "appears twice"),
        ('{"weight": NaN}', "not a number JSON allows"),
        ("[1, 2]", "one JSON object"),
        ("{", "not valid JSON"),
    ],
)
def test_strict_parsing(text: str, message: str) -> None:
    with pytest.raises(validate_plan.PlanReadError, match=message):
        validate_plan.parse_plan(text)


def test_oversized_file_fails(tmp_path: Path) -> None:
    big = tmp_path / "big.json"
    big.write_text(" " * (validate_plan.MAX_BYTES + 1) + "{}", encoding="utf-8")
    with pytest.raises(validate_plan.PlanReadError, match="the limit is"):
        validate_plan.load_plan(big)


def test_command_line_exit_codes(tmp_path: Path, capsys: pytest.CaptureFixture[str]) -> None:
    assert validate_plan.main([str(SAMPLE_PATH)]) == 0
    broken = copy.deepcopy(SAMPLE)
    first_slot(broken)["reps"] = [8, 6]
    bad = tmp_path / "bad.json"
    bad.write_text(json.dumps(broken), encoding="utf-8")
    assert validate_plan.main([str(bad)]) == 1
    assert validate_plan.main([str(tmp_path / "missing.json")]) == 2
    assert "min above its max" in capsys.readouterr().out
