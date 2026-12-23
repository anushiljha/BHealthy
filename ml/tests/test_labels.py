"""Tests for the scoring, and the scores the matcher has to keep."""

import pytest

from meals.__main__ import main
from meals.items import load_items
from meals.labels import FOLDER, Grade, Label, grade, grade_all, read_labels, shares
from meals.matcher import How, Match, default_matcher


def label(answer: str) -> Label:
    return Label("tail", "x", tuple(frozenset(filter(None, one.split("+"))) for one in answer.split("/")))


@pytest.mark.parametrize(
    ("answer", "found", "expected"),
    [
        ("onion", ("onion",), Grade.RIGHT),
        ("onion", (), Grade.MISSED),
        ("onion", ("garlic",), Grade.WRONG),
        ("salt+black pepper", ("salt", "black pepper"), Grade.RIGHT),
        ("salt+black pepper", ("salt",), Grade.WRONG),
        ("sugar/brown sugar", ("brown sugar",), Grade.RIGHT),
        ("quail eggs", (), Grade.RIGHT),
        ("quail eggs", ("egg",), Grade.WRONG),
        ("quail eggs/egg", (), Grade.RIGHT),
        ("", (), Grade.RIGHT),
        ("", ("onion",), Grade.WRONG),
    ],
)
def test_grade(answer: str, found: tuple[str, ...], expected: Grade) -> None:
    assert grade(label(answer), Match(found, "x", How.OWN), load_items()) is expected


# Set a little under what the matcher scored when each file was written. A change to
# the table or the rules that costs more than a name or two fails here.
@pytest.mark.parametrize(
    ("file", "drawn", "right", "wrong"),
    [
        ("test", "common", 0.95, 0.01),
        ("test", "tail", 0.79, 0.01),
        ("test", "indian", 0.89, 0.01),
        ("practice", "common", 0.98, 0.003),
        ("practice", "tail", 0.93, 0.006),
    ],
)
def test_the_matcher_stays_as_good_as_it_was(file: str, drawn: str, right: float, wrong: float) -> None:
    share = shares(grade_all(read_labels(FOLDER / f"{file}.csv"), default_matcher()))[drawn]
    assert share[Grade.RIGHT] >= right
    assert share[Grade.WRONG] <= wrong


def test_no_name_is_labeled_twice_in_a_file() -> None:
    for file in ("practice", "test"):
        names = [(one.drawn == "indian", one.name) for one in read_labels(FOLDER / f"{file}.csv")]
        assert len(names) == len(set(names))


def test_commands(capsys: pytest.CaptureFixture[str]) -> None:
    assert main(["match", "diced red onions", "hazelnut butter"]) == 0
    assert capsys.readouterr().out.splitlines() == [
        "diced red onions: onion (cleaned)",
        "hazelnut butter: not in the pantry table (own)",
    ]
    assert main(["check-names", "test", "--show"]) == 0
    assert "wrong: almond flour -> almonds, not almond flour" in capsys.readouterr().out
