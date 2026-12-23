"""Tests for the phone's file: that nothing is lost in it, and that a bad one is refused."""

import random
import sqlite3
from contextlib import closing
from pathlib import Path

import numpy as np
import pytest

from meals.__main__ import SAMPLE_PANTRY, main
from meals.ideas import Cook, lines, load_cook, read_pantry
from meals.matcher import default_matcher
from meals.phone import RULES, FoodFileError, read, write
from meals.sources import items_of


@pytest.fixture(scope="module")
def cook() -> Cook:
    return load_cook(None)


@pytest.fixture(scope="module")
def built(cook: Cook, tmp_path_factory: pytest.TempPathFactory) -> Path:
    path = tmp_path_factory.mktemp("built") / "food.sqlite"
    write(cook, path)
    return path


@pytest.fixture
def copy(built: Path, tmp_path: Path) -> Path:
    path = tmp_path / "food.sqlite"
    path.write_bytes(built.read_bytes())
    return path


def change(path: Path, sql: str) -> None:
    """Change a file behind the back of its own rules."""
    with closing(sqlite3.connect(path)) as db:
        db.executescript(f"PRAGMA ignore_check_constraints = ON; PRAGMA foreign_keys = OFF; {sql}")


def test_everything_comes_back(cook: Cook, built: Path) -> None:
    back = read(built)
    for part in ("table", "assumed", "roles", "nutrition", "styles", "backing"):
        assert getattr(back, part) == getattr(cook, part), part
    for kind in ("proteins", "bases", "extras"):
        assert getattr(back.foods, kind) == getattr(cook.foods, kind), kind
    assert (back.known.items, back.known.meals) == (cook.known.items, cook.known.meals)
    assert np.array_equal(back.known.together, cook.known.together)


def test_the_file_gives_the_same_ideas(cook: Cook, built: Path) -> None:
    back, rng = read(built), random.Random(4)
    pantry = sorted(items_of(read_pantry(SAMPLE_PANTRY), default_matcher()))
    assert len(cook.ideas(pantry)) == 5
    for size in (40, 30, 25, 20):
        home, avoid = rng.sample(pantry, size), rng.sample(pantry, 2)
        assert list(lines(back.ideas(home, avoid, may_miss=1))) == list(lines(cook.ideas(home, avoid, may_miss=1)))


def test_the_same_counts_give_the_same_file(cook: Cook, built: Path, copy: Path) -> None:
    write(cook, copy)
    assert copy.read_bytes() == built.read_bytes()
    write(read(built), copy)
    assert copy.read_bytes() == built.read_bytes()


def test_no_recipe_is_in_it(built: Path) -> None:
    data = built.read_bytes().lower()
    assert b"soy-garlic" in data
    assert b"weeknight" not in data
    assert b"boneless chicken thighs with" not in data


BROKEN = {
    "holds no pairs": "DELETE FROM pair",
    "holds no proteins that suit a style": "DELETE FROM style_protein",
    "doesn't say how many meals were counted": "DELETE FROM about",
    "has an item in more meals than were counted: onion": "UPDATE item SET meals = 41 WHERE name = 'onion'",
    "has a pair seen more often than one of the two: ": "UPDATE pair SET meals = 39",
    "has an item that doesn't go by its own name: okra": """
        DELETE FROM item_name WHERE item = (SELECT id FROM item WHERE name = 'okra')""",
    "has a serving of something that isn't a protein or a base: tofu": "UPDATE item SET role = NULL WHERE name = 'tofu'",
    "has a base with no place in a title: ": "UPDATE serving SET phrase = '' WHERE kind = 'base'",
    "has a style that needs nothing: pesto": "DELETE FROM style_need WHERE style = (SELECT id FROM style WHERE name = 'pesto')",
    "has a style with no base: pesto": "DELETE FROM style_base WHERE style = (SELECT id FROM style WHERE name = 'pesto')",
    "has a style with a base there's no serving of: ": "DELETE FROM serving WHERE kind = 'base' AND phrase = 'over rice'",
    "has a style with a protein there's no serving of: ": "DELETE FROM serving WHERE kind = 'protein' AND name = 'tofu'",
    "has a style that adds a protein without words for it alone, or the other way around: fried rice": """
        UPDATE style SET how_alone = '' WHERE name = 'fried rice'""",
    "counts a spoon of oil and doesn't say what's in one": "DELETE FROM serving WHERE usda = 'Oil, canola'",
}


def test_every_rule_is_tested() -> None:
    assert [problem.partition(":")[0] for problem in BROKEN] == list(RULES)


@pytest.mark.parametrize(("problem", "sql"), BROKEN.items(), ids=RULES)
def test_a_file_that_breaks_a_rule_is_refused(copy: Path, problem: str, sql: str) -> None:
    change(copy, sql)
    with pytest.raises(FoodFileError) as refused:
        read(copy)
    assert str(refused.value).startswith(f"food.sqlite {problem}")


@pytest.mark.parametrize(
    ("sql", "problem"),
    [
        ("UPDATE item SET meals = -1", "is damaged: CHECK constraint failed in item"),
        ("UPDATE serving SET protein = 250", "is damaged: CHECK constraint failed in serving"),
        ("UPDATE style SET how = CAST(X'F5' AS TEXT) WHERE name = 'pesto'", "is damaged: "),
        ("DELETE FROM item WHERE name = 'tofu'", "is damaged: .* names a row of item that isn't there"),
        ("DROP TABLE pair", "doesn't have the tables of format 1"),
        ("CREATE TRIGGER sly AFTER INSERT ON pair BEGIN DELETE FROM item; END", "doesn't have the tables of format 1"),
        ("PRAGMA user_version = 2", "is in format 2, and only format 1 can be read"),
        ("PRAGMA application_id = 7", "isn't a food file"),
        ("PRAGMA application_id = 0x42484C59", "is a copy of the app's own log, not a food file"),
        ("UPDATE style SET how = 'Add the {moon dust}.' WHERE name = 'pesto'", "has nothing to fill moon dust with in pesto"),
        ("UPDATE style SET title = '{moon dust}' WHERE name = 'pesto'", "has nothing to fill moon dust with in pesto"),
        ("UPDATE serving SET amount = '{cups} cups' WHERE name = 'tofu'", "can't say how much tofu a serving is: cups"),
        ("UPDATE serving SET amount = '' WHERE name = 'tofu'", "can't say how much tofu a serving is"),
        ("UPDATE item SET role = NULL WHERE role = 'vegetable'", "gives no ideas, even with everything at home"),
    ],
)
def test_a_damaged_or_foreign_file_is_refused(copy: Path, sql: str, problem: str) -> None:
    change(copy, sql)
    with pytest.raises(FoodFileError, match=problem):
        read(copy)


def test_half_a_file_is_refused(built: Path, copy: Path, tmp_path: Path) -> None:
    whole = built.read_bytes()
    for left in (whole[:-1], whole[:-4096], whole[: len(whole) // 2], whole[:50]):
        copy.write_bytes(left)
        with pytest.raises(FoodFileError, match="food.sqlite is damaged"):
            read(copy)
    for other in (b"", b"name,meals\ntofu,40\n" * 500):
        copy.write_bytes(other)
        with pytest.raises(FoodFileError, match="food.sqlite isn't a food file"):
            read(copy)
    with pytest.raises(FoodFileError, match="is missing"):
        read(tmp_path / "nothing.sqlite")


def test_a_bad_build_changes_nothing(downloads: Path, copy: Path, capsys: pytest.CaptureFixture[str]) -> None:
    """The small downloads hold four meals, too few for any pair to count."""
    before = copy.read_bytes()
    with pytest.raises(SystemExit):
        main(["build", "--data", str(downloads), "--to", str(copy)])
    assert "holds no pairs" in capsys.readouterr().err
    assert copy.read_bytes() == before
    assert not list(copy.parent.glob("*.new"))


def test_the_commands(tmp_path: Path, capsys: pytest.CaptureFixture[str]) -> None:
    path = tmp_path / "new" / "food.sqlite"
    assert main(["build", "--sample", "--to", str(path)]) == 0
    first = capsys.readouterr().out
    assert "588 items" in first
    assert "from 40 meals" in first
    assert main(["check-file", str(path)]) == 0
    assert capsys.readouterr().out == first
    kitchen = ["ideas", "tofu", "soy sauce", "garlic", "ginger", "broccoli", "rice"]
    assert main([*kitchen, "--file", str(path)]) == 0
    from_file = capsys.readouterr().out
    assert "1 ideas from 6 foods" in from_file
    assert main([*kitchen, "--sample"]) == 0
    assert capsys.readouterr().out == from_file
    path.write_text("not food", encoding="utf-8")
    with pytest.raises(SystemExit):
        main(["check-file", str(path)])
    assert "isn't a food file" in capsys.readouterr().err
