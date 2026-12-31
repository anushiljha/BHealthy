"""Check BHealthy plan files against the program spec.

Usage:
    python tools/validate_plan.py PLAN.json [PLAN.json ...]

First the JSON Schema in docs/specs/program.schema.json checks the shape of the
file. Then come the checks a schema can't express: ids that must exist, ids used
twice, [min, max] pairs in the wrong order, exactly one default gym, and so on.

Every problem is printed with its place in the file. The exit code is 1 when any
file has an error and 2 when a file can't be read. Warnings, such as an exercise
nothing uses, are printed but don't fail the check.

Needs Python 3.10 or later and the packages in tools/requirements.txt.
"""

from __future__ import annotations

import json
import sys
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any

from jsonschema import Draft202012Validator, validators

SCHEMA_PATH = Path(__file__).resolve().parent.parent / "docs" / "specs" / "program.schema.json"

# A real plan is a few dozen kilobytes. Anything far bigger is a mistake or an attack.
MAX_BYTES = 1_000_000

# Keys whose value may be a [min, max] pair.
PAIR_KEYS = {
    "sets", "reps", "seconds", "meters", "steps",
    "rir", "last_set_rir", "within_round", "after_round", "weeks",
}

TARGET_KEYS = ("reps", "seconds", "meters", "steps")

# JSON Schema counts 3.0 as an integer. The app reads whole numbers only when
# they are written as one, so this validator agrees with it: 3 passes, 3.0 doesn't.
_TYPE_CHECKER = Draft202012Validator.TYPE_CHECKER.redefine(
    "integer", lambda _checker, instance: isinstance(instance, int) and not isinstance(instance, bool)
)
PlanValidator = validators.extend(Draft202012Validator, type_checker=_TYPE_CHECKER)


class PlanReadError(Exception):
    """The file couldn't be read as JSON at all."""


@dataclass
class Report:
    errors: list[str] = field(default_factory=list)
    warnings: list[str] = field(default_factory=list)

    def error(self, where: str, message: str) -> None:
        self.errors.append(f"{where}: {message}")

    def warn(self, where: str, message: str) -> None:
        self.warnings.append(f"{where}: {message}")


def load_schema() -> dict[str, Any]:
    return json.loads(SCHEMA_PATH.read_text(encoding="utf-8"))


def _reject_duplicate_keys(pairs: list[tuple[str, Any]]) -> dict[str, Any]:
    result: dict[str, Any] = {}
    for key, value in pairs:
        if key in result:
            raise PlanReadError(f"the key {key!r} appears twice in one object")
        result[key] = value
    return result


def _reject_constant(name: str) -> None:
    raise PlanReadError(f"{name} is not a number JSON allows")


def parse_plan(text: str) -> dict[str, Any]:
    """Parse plan JSON strictly: no repeated keys, no NaN or Infinity."""
    try:
        plan = json.loads(
            text,
            object_pairs_hook=_reject_duplicate_keys,
            parse_constant=_reject_constant,
        )
    except json.JSONDecodeError as exc:
        raise PlanReadError(f"not valid JSON: {exc}") from exc
    if not isinstance(plan, dict):
        raise PlanReadError("the file must hold one JSON object")
    return plan


def load_plan(path: Path) -> dict[str, Any]:
    size = path.stat().st_size
    if size > MAX_BYTES:
        raise PlanReadError(f"the file is {size:,} bytes; the limit is {MAX_BYTES:,}")
    # utf-8-sig also accepts the byte-order mark some Windows editors add.
    return parse_plan(path.read_text(encoding="utf-8-sig"))


def _describe(error: Any) -> str:
    """Plain wording for the schema errors whose default message is unclear."""
    if error.validator == "oneOf":
        if isinstance(error.instance, dict):
            return "needs exactly one target: reps, seconds, meters or steps"
        number = error.schema["oneOf"][0]
        low, high = number["minimum"], number["maximum"]
        shown = json.dumps(error.instance)
        return f"{shown} should be a whole number from {low} to {high}, or a [min, max] pair of them"
    return error.message


def check_schema(plan: dict[str, Any], schema: dict[str, Any], report: Report) -> None:
    validator = PlanValidator(schema)
    for error in sorted(validator.iter_errors(plan), key=lambda e: list(e.absolute_path)):
        report.error(error.json_path, _describe(error))


def _ids(items: list[dict[str, Any]], where: str, report: Report) -> set[str]:
    seen: set[str] = set()
    for index, item in enumerate(items):
        item_id = item["id"]
        if item_id in seen:
            report.error(f"{where}[{index}].id", f"{item_id!r} is used twice")
        seen.add(item_id)
    return seen


def _check_pairs(node: Any, where: str, report: Report) -> None:
    if isinstance(node, dict):
        for key, value in node.items():
            path = f"{where}.{key}"
            if (
                key in PAIR_KEYS
                and isinstance(value, list)
                and len(value) == 2
                and all(isinstance(v, (int, float)) for v in value)
                and value[0] > value[1]
            ):
                report.error(path, f"{value} has its min above its max")
            _check_pairs(value, path, report)
    elif isinstance(node, list):
        for index, value in enumerate(node):
            _check_pairs(value, f"{where}[{index}]", report)


def _week_set(weeks: int | list[int]) -> set[int]:
    if isinstance(weeks, int):
        return {weeks}
    return set(range(weeks[0], weeks[1] + 1))


def check_references(plan: dict[str, Any], report: Report) -> None:
    """Checks that need the whole file. Run only on a schema-valid plan."""
    exercises = {e["id"]: e for e in plan["exercises"]}
    _ids(plan["exercises"], "$.exercises", report)
    workout_ids = _ids(plan["workouts"], "$.workouts", report)
    warmup_ids = _ids(plan.get("warmups", []), "$.warmups", report)
    _ids(plan["gyms"], "$.gyms", report)
    _ids(plan["phases"], "$.phases", report)
    week_type_ids = _ids(plan["weeks"]["types"], "$.weeks.types", report)

    _check_pairs(plan, "$", report)

    weekly = plan.get("weekly_target")
    if weekly and weekly["floor"] > weekly["full"]:
        report.error("$.weekly_target", f"floor {weekly['floor']} is above full {weekly['full']}")

    walk_run = plan.get("walk_run")
    if walk_run:
        _ids(walk_run["stages"], "$.walk_run.stages", report)
        for s_index, stage in enumerate(walk_run["stages"]):
            if stage["rounds"] > 1 and "walk_seconds" not in stage:
                report.error(f"$.walk_run.stages[{s_index}]", "more than one round needs walk_seconds between them")

    # Phases and the rotation.
    in_rotation: set[str] = set()
    for p_index, phase in enumerate(plan["phases"]):
        for r_index, workout_id in enumerate(phase["rotation"]):
            if workout_id not in workout_ids:
                report.error(f"$.phases[{p_index}].rotation[{r_index}]", f"{workout_id!r} is not a workout id")
            in_rotation.add(workout_id)

    # Week types and the calendar.
    # A week type the calendar doesn't use is fine: it's kept for weeks picked by hand.
    weeks = plan["weeks"]
    if weeks["default_type"] not in week_type_ids:
        report.error("$.weeks.default_type", f"{weeks['default_type']!r} is not a week type id")
    covered: dict[int, int] = {}
    for c_index, entry in enumerate(weeks.get("calendar", [])):
        where = f"$.weeks.calendar[{c_index}]"
        if entry["type"] not in week_type_ids:
            report.error(f"{where}.type", f"{entry['type']!r} is not a week type id")
        for week in sorted(_week_set(entry["weeks"])):
            if week in covered:
                report.error(f"{where}.weeks", f"week {week} is already in calendar[{covered[week]}]")
            covered.setdefault(week, c_index)

    # Gyms.
    defaults = [g["id"] for g in plan["gyms"] if g.get("default", False)]
    if len(defaults) != 1:
        report.error("$.gyms", f"exactly one gym needs \"default\": true; found {len(defaults)}")
    substituted: set[str] = set()
    for g_index, gym in enumerate(plan["gyms"]):
        for original, replacement in gym.get("substitutes", {}).items():
            where = f"$.gyms[{g_index}].substitutes.{original}"
            if original not in in_rotation:
                report.error(where, f"{original!r} is not a workout in any rotation")
            if replacement not in workout_ids:
                report.error(where, f"{replacement!r} is not a workout id")
            substituted.add(replacement)

    # Exercises.
    for e_index, exercise in enumerate(plan["exercises"]):
        if exercise.get("drop_sets", False) and exercise["load"] == "bodyweight":
            report.error(f"$.exercises[{e_index}]", f"{exercise['id']!r} is bodyweight, so it can't have drop sets")

    # Workouts, blocks and slots.
    used_exercises: set[str] = set()
    used_warmups: set[str] = set()
    for w_index, workout in enumerate(plan["workouts"]):
        w_where = f"$.workouts[{w_index}]"
        if workout["id"] not in in_rotation and workout["id"] not in substituted:
            report.warn(w_where, f"workout {workout['id']!r} is in no rotation and no gym substitutes it")
        if "warmup" in workout:
            used_warmups.add(workout["warmup"])
            if workout["warmup"] not in warmup_ids:
                report.error(f"{w_where}.warmup", f"{workout['warmup']!r} is not a warm-up id")
        for b_index, block in enumerate(workout["blocks"]):
            for s_index, slot in enumerate(block["slots"]):
                where = f"{w_where}.blocks[{b_index}].slots[{s_index}]"
                exercise_id = slot["exercise"]
                used_exercises.add(exercise_id)
                exercise = exercises.get(exercise_id)
                if exercise is None:
                    report.error(f"{where}.exercise", f"{exercise_id!r} is not an exercise id")
                elif exercise.get("drop_sets", False) and "reps" not in slot:
                    report.error(where, f"{exercise_id!r} allows drop sets, so its slot must count reps")
                for k_index, swap_id in enumerate(slot.get("swaps", [])):
                    used_exercises.add(swap_id)
                    if swap_id not in exercises:
                        report.error(f"{where}.swaps[{k_index}]", f"{swap_id!r} is not an exercise id")
                    elif swap_id == exercise_id:
                        report.error(f"{where}.swaps[{k_index}]", "an exercise can't be its own swap")

    for e_index, exercise in enumerate(plan["exercises"]):
        if exercise["id"] not in used_exercises:
            report.warn(f"$.exercises[{e_index}]", f"exercise {exercise['id']!r} is never used")
    for u_index, warmup in enumerate(plan.get("warmups", [])):
        if warmup["id"] not in used_warmups:
            report.warn(f"$.warmups[{u_index}]", f"warm-up {warmup['id']!r} is never used")


def validate(plan: dict[str, Any], schema: dict[str, Any] | None = None) -> Report:
    report = Report()
    check_schema(plan, schema or load_schema(), report)
    # The cross-checks assume the shape is right, so they wait for a clean schema pass.
    if not report.errors:
        check_references(plan, report)
    return report


def main(argv: list[str]) -> int:
    if not argv:
        print("usage: python tools/validate_plan.py PLAN.json [PLAN.json ...]", file=sys.stderr)
        return 2
    schema = load_schema()
    worst = 0
    for name in argv:
        path = Path(name)
        try:
            plan = load_plan(path)
        except (OSError, UnicodeDecodeError, PlanReadError) as exc:
            print(f"{path}: can't read: {exc}")
            worst = 2
            continue
        report = validate(plan, schema)
        if report.errors:
            worst = max(worst, 1)
            print(f"{path}: {len(report.errors)} error(s), {len(report.warnings)} warning(s)")
        else:
            counts = f"{len(plan['workouts'])} workouts, {len(plan['exercises'])} exercises"
            print(f"{path}: ok ({counts}), {len(report.warnings)} warning(s)")
        for line in report.errors:
            print(f"  error    {line}")
        for line in report.warnings:
            print(f"  warning  {line}")
    return worst


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
