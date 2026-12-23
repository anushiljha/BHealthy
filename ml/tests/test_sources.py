"""Tests for reading meals out of the downloads."""

from pathlib import Path
from zipfile import ZipFile

import pytest

from meals import sources
from meals.sources import DownloadError, Meal, Nutrition, read_meals, read_nutrition


def test_only_meals_are_read_and_only_their_items_kept(downloads: Path) -> None:
    assert read_meals(downloads) == [
        Meal("food_com", frozenset({"chicken thigh", "soy sauce", "bok choy", "salt"}), 30),
        Meal("food_com", frozenset({"chicken thigh", "soy sauce", "rice"}), 30),
        Meal("indian", frozenset({"paneer", "peas", "salt"}), 45),
        Meal("indian", frozenset({"white fish", "lemon"}), 45),
    ]


def test_a_missing_download_says_where_to_get_it(downloads: Path) -> None:
    (downloads / "indian-recipes.zip").unlink()
    with pytest.raises(DownloadError, match=r"indian-recipes\.zip is missing\. Download it from https://www\.kaggle\.com"):
        read_meals(downloads)


def test_another_version_of_a_download_is_refused(downloads: Path) -> None:
    changed = sources.load_sources()
    changed["indian"]["sha256"] = "0" * 64
    with pytest.raises(DownloadError, match="isn't the version"):
        read_meals(downloads, changed)


def test_another_download_under_the_same_name_is_refused(downloads: Path) -> None:
    with ZipFile(downloads / "food-com-2019.zip", "w") as download:
        download.writestr("other.csv", "a,b")
    with pytest.raises(DownloadError, match=r"holds no RAW_recipes\.csv"):
        read_meals(downloads)


def test_nutrition_is_read_by_the_exact_name(downloads: Path) -> None:
    assert read_nutrition(downloads, ["Lentils, raw"]) == {"Lentils, raw": Nutrition(protein=10, calories=200)}


def test_a_food_usda_does_not_have_is_refused(downloads: Path) -> None:
    with pytest.raises(DownloadError, match="no protein or calories for: Moon dust; Unicorn, raw"):
        read_nutrition(downloads, ["Lentils, raw", "Moon dust", "Unicorn, raw"])
