"""Publish a checked plan to the folder the phone reads.

Usage:
    python tools/publish_plan.py PLAN.json FOLDER [--new-ids]

The plan being edited and the plan the phone reads are two files. This moves a
plan from the first to the second, as FOLDER/plan.json:

1. It runs the checks of validate_plan.py. A plan that fails isn't published.
2. It compares the plan with the one already there and prints what changes.
3. It stops if an exercise kept its name but got a new id, since that would split
   its history in two. --new-ids publishes anyway.
4. It writes beside the old file, then swaps the two in one step, so a phone
   reading at that moment gets one whole version or the other.

FOLDER must exist and hold nothing else, since everything in it can be read
through the address. The exit code is 0 when the plan is published or already
was, 1 when it's refused and 2 when something can't be read or written.

See docs/specs/plan-updates.md.
"""

from __future__ import annotations

import argparse
import os
import sys
import tempfile
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any

# Isolated mode (python -I) leaves this folder off the path.
sys.path.insert(0, str(Path(__file__).resolve().parent))
import validate_plan  # noqa: E402

PUBLISHED_NAME = "plan.json"


@dataclass
class Changes:
    added: list[str] = field(default_factory=list)
    dropped: list[str] = field(default_factory=list)
    renamed: list[str] = field(default_factory=list)
    workouts: list[str] = field(default_factory=list)
    # Exercises with the same name under a new id: (name, old id, new id).
    new_ids: list[tuple[str, str, str]] = field(default_factory=list)

    def lines(self) -> list[str]:
        groups = [("added", self.added), ("dropped", self.dropped), ("renamed", self.renamed), ("workouts changed", self.workouts)]
        return [f"{title}: {', '.join(names)}" for title, names in groups if names]


def _plain(name: str) -> str:
    """A name without capitals or spaces, which don't make it another exercise."""
    return "".join(name.split()).casefold()


def compare(old: dict[str, Any], new: dict[str, Any]) -> Changes:
    """What `new` changes, in its own order. The app works out the same in PlanChanges.swift."""
    before = {e["id"]: e["name"] for e in old["exercises"]}
    after = {e["id"]: e["name"] for e in new["exercises"]}
    dropped = {id_: name for id_, name in before.items() if id_ not in after}
    added = {id_: name for id_, name in after.items() if id_ not in before}
    old_ids = {_plain(name): id_ for id_, name in dropped.items()}
    old_workouts = {w["id"]: w for w in old["workouts"]}
    new_workouts = {w["id"] for w in new["workouts"]}
    return Changes(
        added=list(added.values()),
        dropped=list(dropped.values()),
        renamed=[f"{before[i]} -> {name}" for i, name in after.items() if i in before and before[i] != name],
        workouts=[w["name"] for w in new["workouts"] if old_workouts.get(w["id"]) != w]
        + [f"{w['name']} (dropped)" for w in old["workouts"] if w["id"] not in new_workouts],
        new_ids=[(name, old_ids[_plain(name)], id_) for id_, name in added.items() if _plain(name) in old_ids],
    )


def replace_file(target: Path, data: bytes) -> None:
    """Write `data` beside `target`, then swap it in. A failure leaves the old file."""
    handle, name = tempfile.mkstemp(prefix=".publishing-", dir=target.parent)
    try:
        with os.fdopen(handle, "wb") as file:
            file.write(data)
            file.flush()
            os.fsync(file.fileno())
        os.replace(name, target)
    except BaseException:
        Path(name).unlink(missing_ok=True)
        raise


def publish(source: Path, folder: Path, allow_new_ids: bool = False) -> int:
    if not folder.is_dir():
        print(f"{folder}: there's no such folder; make one that holds only the published plan")
        return 2
    others = sorted(p.name for p in folder.iterdir() if p.name != PUBLISHED_NAME)
    if others:
        print(f"{folder}: also holds {', '.join(others)}, which the address would share; use a folder of its own")
        return 2
    try:
        # The bytes that were checked are the bytes that get published.
        data = source.read_bytes()
        if len(data) > validate_plan.MAX_BYTES:
            print(f"{source}: is over {validate_plan.MAX_BYTES:,} bytes")
            return 1
        plan = validate_plan.parse_plan(data.decode("utf-8-sig"))
    except (OSError, UnicodeDecodeError, validate_plan.PlanReadError) as exc:
        print(f"{source}: can't read: {exc}")
        return 2
    report = validate_plan.validate(plan)
    if report.errors:
        print(f"{source}: not published, {len(report.errors)} error(s)")
        for line in report.errors:
            print(f"  error    {line}")
        return 1

    target = folder / PUBLISHED_NAME
    if target.exists():
        try:
            published = target.read_bytes()
            if published == data:
                print(f"{target}: already published, nothing to do")
                return 0
            old = validate_plan.parse_plan(published.decode("utf-8-sig"))
            broken = bool(validate_plan.validate(old).errors)
        except (UnicodeDecodeError, validate_plan.PlanReadError):
            broken = True
        except OSError as exc:
            print(f"{target}: can't read: {exc}")
            return 2
        if broken:
            print(f"{target}: the plan there is broken, so there's nothing to compare with")
        else:
            changes = compare(old, plan)
            for line in changes.lines() or ["no exercise or workout changes"]:
                print(f"  {line}")
            if changes.new_ids and not allow_new_ids:
                print(f"{source}: not published. These kept their name but got a new id, which would split their history:")
                for name, before, after in changes.new_ids:
                    print(f"  {name}: {before} -> {after}")
                print("Put the old ids back, or publish anyway with --new-ids.")
                return 1
    try:
        replace_file(target, data)
    except OSError as exc:
        print(f"{target}: can't write: {exc}")
        return 2
    print(f"{target}: published ({len(plan['workouts'])} workouts, {len(plan['exercises'])} exercises)")
    return 0


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description="Publish a checked plan to the folder the phone reads.")
    parser.add_argument("plan", type=Path)
    parser.add_argument("folder", type=Path)
    parser.add_argument("--new-ids", action="store_true", help="publish even if an exercise's id changed")
    args = parser.parse_args(argv)
    return publish(args.plan, args.folder, args.new_ids)


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
