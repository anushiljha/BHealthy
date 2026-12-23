"""The meals that pairings are counted from and what's in foods, straight from the downloads.

All that's kept of a recipe is which pantry items it uses and how long it says it takes.
Its title, amounts and steps are never stored.
"""

from __future__ import annotations

import ast
import csv
import hashlib
import io
import tomllib
from collections.abc import Callable, Iterable, Iterator
from dataclasses import dataclass
from pathlib import Path
from zipfile import ZipFile

from .matcher import Matcher, default_matcher
from .names import HERE, plain

Row = dict[str, str]

SAMPLE = HERE.parent / "sample"


class DownloadError(Exception):
    """A download is missing, or isn't the one the counts were made from."""


@dataclass(frozen=True)
class Nutrition:
    """What USDA says is in 100 g of a food."""

    protein: float  # grams
    calories: float


@dataclass(frozen=True)
class Meal:
    source: str
    items: frozenset[str]
    minutes: int = 0  # as the recipe states them, or 0 when it doesn't


def _food_com(row: Row, rules: dict) -> list[str]:
    """The ingredient names of a Food.com recipe, or none if it isn't a meal."""

    def tagged(tags: list[str]) -> bool:  # looked up in the text, since parsing every list takes far longer
        return any(f"'{tag}'" in row["tags"] for tag in tags)

    return ast.literal_eval(row["ingredients"]) if tagged(rules["meal"]) and not tagged(rules["not_meal"]) else []


def _indian(row: Row, rules: dict) -> list[str]:
    """The same for the Indian set, which has a cuisine and a title to go by."""
    title = f" {plain(row['TranslatedRecipeName'])} "
    is_meal = row["Cuisine"].strip("\ufeff ") in rules["meal"] and not any(f" {word} " in title for word in rules["not_meal"])
    return row["Cleaned-Ingredients"].split(",") if is_meal else []


# The sources that hold recipes. The USDA tables are in sources.toml too.
NAMES_IN: dict[str, Callable[[Row, dict], list[str]]] = {"food_com": _food_com, "indian": _indian}


def load_sources(path: Path = HERE / "sources.toml") -> dict[str, dict]:
    return tomllib.loads(path.read_text(encoding="utf-8"))


def read_rows(folder: Path, source: dict) -> Iterator[Row]:
    """The rows of one download, once its table is known to be the right one."""
    path = folder / source["file"]
    if not path.is_file():
        raise DownloadError(f"{path} is missing. Download it from {source['page']}")
    with ZipFile(path) as download:
        if source["table"] not in download.namelist():
            raise DownloadError(f"{path} holds no {source['table']}. Is it from {source['page']}?")
        with download.open(source["table"]) as table:
            if hashlib.file_digest(table, "sha256").hexdigest() != source["sha256"]:
                raise DownloadError(f"{source['table']} in {path} isn't the version these counts were made from")
        with download.open(source["table"]) as table:
            yield from csv.DictReader(io.TextIOWrapper(table, encoding="utf-8-sig", newline=""))


def read_meals(folder: Path, sources: dict[str, dict] | None = None, matcher: Matcher | None = None) -> list[Meal]:
    """Every meal with at least two pantry items, since one alone goes with nothing."""
    matcher = matcher or default_matcher()
    sources = sources or load_sources()
    meals = []
    for name, names_in in NAMES_IN.items():
        source = sources[name]
        for row in read_rows(folder, source):
            items = items_of(names_in(row, source), matcher)
            if len(items) > 1:
                meals.append(Meal(name, items, int(row[source["minutes"]] or 0)))
    return meals


def read_nutrition(folder: Path, foods: Iterable[str], sources: dict[str, dict] | None = None) -> dict[str, Nutrition]:
    """What's in each of these USDA foods, by their exact names."""
    sources = sources or load_sources()
    wanted = set(foods)
    names = {row["fdc_id"]: row["description"] for row in read_rows(folder, sources["usda_foods"]) if row["description"] in wanted}
    amounts = sources["usda_amounts"]
    asked = {amounts["protein"]: "protein", amounts["calories"]: "calories"}
    found: dict[str, dict[str, float]] = {food: {} for food in wanted}
    for row in read_rows(folder, amounts):
        if row["fdc_id"] in names and row["nutrient_id"] in asked:
            found[names[row["fdc_id"]]][asked[row["nutrient_id"]]] = float(row["amount"])
    if missing := sorted(food for food, amount in found.items() if len(amount) < len(asked)):
        raise DownloadError(f"USDA has no protein or calories for: {'; '.join(missing)}")
    return {food: Nutrition(**amount) for food, amount in found.items()}


def read_sample(folder: Path = SAMPLE, matcher: Matcher | None = None) -> tuple[list[Meal], dict[str, Nutrition]]:
    """The recipes written for this repo, and USDA's numbers, for when there are no downloads."""
    matcher = matcher or default_matcher()
    recipes = tomllib.loads((folder / "recipes.toml").read_text(encoding="utf-8")).values()
    meals = [Meal("sample", items_of(recipe["ingredients"], matcher), recipe["minutes"]) for recipe in recipes]
    with (folder / "usda.csv").open(encoding="utf-8", newline="") as table:
        return meals, {row["food"]: Nutrition(float(row["protein"]), float(row["calories"])) for row in csv.DictReader(table)}


def items_of(names: Iterable[str], matcher: Matcher) -> frozenset[str]:
    return frozenset(item for name in names for item in matcher.match(name).items)
