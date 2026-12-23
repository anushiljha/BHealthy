"""How often the matcher is right, on names labeled by hand.

An answer in the label files is a pantry item. "a/b" means either will do, "a+b" means
both, and an empty one means the name isn't food. An answer that isn't in the table,
such as quail eggs, says the name should stay an item of its own.
"""

from __future__ import annotations

import csv
from collections import Counter
from collections.abc import Iterable, Iterator
from dataclasses import dataclass
from enum import StrEnum
from pathlib import Path

from .items import ItemTable
from .matcher import Match, Matcher

FOLDER = Path(__file__).resolve().parent.parent / "labels"


class Grade(StrEnum):
    RIGHT = "right"
    MISSED = "missed"  # there's an item for it, and the matcher didn't find it
    WRONG = "wrong"  # the matcher named another item


@dataclass(frozen=True)
class Label:
    drawn: str  # how the name was picked: common, tail or indian
    name: str
    answers: tuple[frozenset[str], ...]  # any one of these sets is right


@dataclass(frozen=True)
class Graded:
    label: Label
    match: Match
    grade: Grade


def read_labels(path: Path) -> list[Label]:
    with path.open(encoding="utf-8", newline="") as file:
        return [
            Label(row["drawn"], row["name"], tuple(frozenset(filter(None, one.split("+"))) for one in row["answer"].split("/")))
            for row in csv.DictReader(file)
        ]


def grade(label: Label, match: Match, table: ItemTable) -> Grade:
    found = frozenset(match.items)
    if found:
        return Grade.RIGHT if found in label.answers else Grade.WRONG
    # Nothing found is right unless every answer is something the table holds.
    has_item = all(answer and all(item in table for item in answer) for answer in label.answers)
    return Grade.MISSED if has_item else Grade.RIGHT


def grade_all(labels: Iterable[Label], matcher: Matcher) -> list[Graded]:
    return [Graded(label, found, grade(label, found, matcher.table)) for label in labels for found in [matcher.match(label.name)]]


def shares(graded: Iterable[Graded]) -> dict[str, dict[Grade, float]]:
    """The share of each grade, for each way of drawing names."""
    counts: dict[str, Counter[Grade]] = {}
    for one in graded:
        counts.setdefault(one.label.drawn, Counter())[one.grade] += 1
    return {drawn: {g: count[g] / count.total() for g in Grade} for drawn, count in counts.items()}


def report(graded: list[Graded], *, show: bool = False) -> Iterator[str]:
    sizes = Counter(one.label.drawn for one in graded)
    yield f"{'drawn':<8}{'names':>6}" + "".join(f"{g:>9}" for g in Grade)
    for drawn, share in shares(graded).items():
        yield f"{drawn:<8}{sizes[drawn]:>6}" + "".join(f"{share[g]:>9.1%}" for g in Grade)
    if show:
        for one in graded:
            if one.grade is not Grade.RIGHT:
                expected = " or ".join(" + ".join(sorted(answer)) for answer in one.label.answers)
                yield f"  {one.grade}: {one.label.name} -> {' + '.join(one.match.items) or 'nothing'}, not {expected}"
