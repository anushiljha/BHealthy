"""A small made-up set of recipes, so the tests need no download."""

import csv
import hashlib
import io
import random
from pathlib import Path
from zipfile import ZipFile

import pytest

from meals import sources
from meals.sources import Meal
from meals.styles import load_foods

KITCHENS = (
    (["tofu", "shrimp"], ["bok choy", "snow peas"], ["rice", "udon noodles"], ["soy sauce", "sesame oil", "hoisin sauce"]),
    (["ground beef", "black beans"], ["corn", "avocado"], ["tortillas", "corn tortillas"], ["cumin", "salsa", "cilantro"]),
)


@pytest.fixture(scope="session")
def two_kitchens() -> list[Meal]:
    """1,500 meals from two kitchens that never share a food, except garlic and salt."""
    rng = random.Random(5)
    meals = []
    for _ in range(1500):
        proteins, vegetables, bases, flavors = rng.choice(KITCHENS)
        items = {"salt", rng.choice(proteins), rng.choice(vegetables), rng.choice(bases), *rng.sample(flavors, 2)}
        meals.append(Meal("food_com", frozenset(items | set(rng.sample(["garlic"], rng.randint(0, 1))))))
    return meals


def write_download(path: Path, table: str, rows: list[dict[str, str]]) -> str:
    """Add one table to a zip the way the downloads come, and return its checksum."""
    text = io.StringIO(newline="")
    writer = csv.DictWriter(text, fieldnames=list(rows[0]))
    writer.writeheader()
    writer.writerows(rows)
    data = text.getvalue().encode("utf-8-sig")
    with ZipFile(path, "a") as download:
        download.writestr(table, data)
    return hashlib.sha256(data).hexdigest()


def food_com(ingredients: list[str], *tags: str, minutes: int = 30) -> dict[str, str]:
    return {"name": "x", "minutes": str(minutes), "tags": str(list(tags)), "ingredients": str(ingredients)}


def indian(title: str, cuisine: str, ingredients: str) -> dict[str, str]:
    return {"TranslatedRecipeName": title, "Cuisine": cuisine, "Cleaned-Ingredients": ingredients, "TotalTimeInMins": "45"}


@pytest.fixture
def downloads(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> Path:
    """A folder with the downloads in small, and the checksums to match."""
    real = sources.load_sources()
    foods = load_foods()
    usda = sorted({card.usda for card in (*foods.proteins.values(), *foods.bases.values())})
    rows = {
        "food_com": [
            food_com(["boneless chicken thighs", "low sodium soy sauce", "bok choy", "salt"], "course", "main-dish"),
            food_com(["chicken thighs", "soy sauce", "rice"], "stir-fry"),
            food_com(["flour", "sugar", "butter"], "desserts", "brunch"),
            food_com(["flour", "yeast"], "pasta-rice-and-grains"),
            food_com(["eggs", "devil's own dust"], "breakfast"),
        ],
        "indian": [
            indian("Matar Paneer Recipe", "North Indian Recipes", "paneer,green peas (matar),salt"),
            indian("Steamed Fish Recipe", "Gujarati Recipes\ufeff", "fish fillets,lemon"),
            indian("Mint Chutney Recipe", "Indian", "mint leaves (pudina),green chillies"),
            indian("Penne Recipe", "Italian Recipes", "penne pasta,tomato"),
        ],
        "usda_foods": [{"fdc_id": str(number), "description": food} for number, food in enumerate([*usda, "Moon dust"])],
        # Ten grams of protein in everything, and 200 of something else
        "usda_amounts": [
            {"fdc_id": str(number), "nutrient_id": nutrient, "amount": amount}
            for number in range(len(usda))
            for nutrient, amount in (("1003", "10.0"), ("1008", "200"))
        ],
    }
    for name, source in real.items():
        source["sha256"] = write_download(tmp_path / source["file"], source["table"], rows[name])
    monkeypatch.setattr(sources, "load_sources", lambda: real)
    return tmp_path
