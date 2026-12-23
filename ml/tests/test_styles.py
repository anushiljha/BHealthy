"""Tests for the hand-written cards: that they're complete, and say nothing they shouldn't."""

from pathlib import Path

import pytest

from meals.items import load_items
from meals.names import plain
from meals.styles import Style, blanks, load_foods, load_styles

FOODS, STYLES, TABLE = load_foods(), load_styles(), load_items()
BY_NAME = {style.name: style for style in STYLES}


def test_every_card_is_there() -> None:
    assert len(STYLES) == 18
    assert len(FOODS.proteins) == 11
    assert all(food.say() and str(food.grams) in food.say() for food in (*FOODS.proteins.values(), *FOODS.bases.values()))
    assert all(food.say() and food.grams for food in FOODS.extras.values())
    assert all(food.before or food.after for food in FOODS.proteins.values())
    assert all(food.phrase for food in FOODS.bases.values())


def test_counted_food_is_said_in_ones() -> None:
    egg = FOODS.proteins["egg"]
    assert (egg.say(), egg.say(100), egg.say(50)) == ("4 eggs (200 g)", "2 eggs (100 g)", "1 egg (50 g)")


@pytest.mark.parametrize("style", STYLES, ids=lambda style: style.name)
def test_a_how_to_names_no_food_the_style_could_do_without(style: Style) -> None:
    """A food named outright has to be in every swap, or someone who has lime is told lemon."""
    always = [[f" {plain(item)} " for item in options] for options in (*style.needs, style.bases)]
    names = {name for name, item in TABLE.names.items() if TABLE.shelf[item] != "staple"} - {"vegetable"}
    for text in (style.how, style.alone_how):
        for blank in blanks(text):
            text = text.replace(f"{{{blank}}}", ".")
        words = f" {plain(text)} "
        for name in (f" {name} " for name in names):
            assert name not in words or any(all(name in option for option in options) for options in always), name


def test_a_style_that_brings_a_protein_reads_well_without_another() -> None:
    title, how = BY_NAME["scramble"].words_for("egg")
    assert "{protein}" not in title + how
    assert "{protein}" in "".join(BY_NAME["scramble"].words_for("shrimp"))


def test_every_style_counts_one_fat() -> None:
    """Oil, or a fat of its own, or a sandwich nobody fries."""
    fats = {"butter", "olive oil", "mayonnaise"}
    for style in STYLES:
        own = any(fats.intersection(options) for options in style.needs)
        assert style.oil != own, style.name


def test_families() -> None:
    assert "chicken thigh" in FOODS.family_of("chicken breast")
    assert FOODS.family_of("tofu") == ("tofu",)


GOOD = '[plain]\nneeds = [["garlic"]]\nnice = []\nbases = ["rice"]\nhow = "Cook the {protein}."\n'


@pytest.mark.parametrize(
    ("old", "new", "problem"),
    [
        ('"garlic"', '"moon dust"', "plain: not in the pantry table: moon dust"),
        ('"rice"', '"wild rice"', "plain: no serving in foods.toml for wild rice"),
        ("{protein}", "{lemon}", "plain: nothing fills lemon"),
        ('}."', '}."\nadds = { egg = 50 }', "plain: `adds` and `alone` go together"),
        ('}."', '}."\nadds = { bacon = 50 }\nalone.how = "Fry it."', "plain: no serving in foods.toml for bacon"),
    ],
)
def test_a_broken_style_is_refused(tmp_path: Path, old: str, new: str, problem: str) -> None:
    path = tmp_path / "styles.toml"
    path.write_text(GOOD, encoding="utf-8")
    assert [style.name for style in load_styles(path=path)] == ["plain"]
    path.write_text(GOOD.replace(old, new), encoding="utf-8")
    with pytest.raises(ValueError, match=problem):
        load_styles(path=path)
