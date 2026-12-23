"""Tests for the recipes written for this repo."""

import tomllib

from meals.matcher import default_matcher
from meals.sources import SAMPLE, read_sample
from meals.styles import load_foods


def test_every_line_is_a_pantry_item() -> None:
    recipes = tomllib.loads((SAMPLE / "recipes.toml").read_text(encoding="utf-8"))
    assert len(recipes) == 40
    names = {name for recipe in recipes.values() for name in recipe["ingredients"]}
    assert not [name for name in names if not default_matcher().match(name).items]


def test_the_sample_has_numbers_for_every_serving() -> None:
    """A new food in foods.toml needs its row in usda.csv too."""
    meals, nutrition = read_sample()
    assert len(meals) == 40
    assert set(nutrition) == load_foods().usda
    assert nutrition["Lentils, raw"].protein == 24.63
