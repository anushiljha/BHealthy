"""How many ideas does a kitchen give? Measured on a full one, a normal week and half of it."""

from __future__ import annotations

import random
from collections.abc import Iterator, Sequence
from statistics import median, quantiles

from .ideas import Cook

DRAWS = 200


def spread(counts: Sequence[int]) -> str:
    tenths = quantiles(counts, n=10, method="inclusive")
    return f"{median(counts):.0f} in the middle, {tenths[0]:.0f} to {tenths[-1]:.0f} for 8 in 10, {min(counts)} at worst"


def report(cook: Cook, pantry: Sequence[str]) -> Iterator[str]:
    """`pantry` is items, not names."""
    rng = random.Random(3)
    proteins = [item for item in pantry if item in cook.foods.proteins]
    vegetables = [item for item in pantry if item in cook.roles["vegetable"]]
    basics = [item for item in pantry if item not in proteins and item not in vegetables]
    every = len(cook.foods.proteins) * len(cook.styles)
    meals = sum(backing.meals for backing in cook.backing.values())
    yield f"{len(cook.backing)} of {every} proteins and styles go together, by {meals:,} meals"
    ideas = cook.ideas(pantry)
    grams, calories = [idea.grams for idea in ideas], [idea.rough_calories for idea in ideas]
    yield (
        f"All {len(pantry)} at home: {len(ideas)} ideas, {min(grams):.0f} to {max(grams):.0f} g of protein, "
        f"roughly {min(calories)} to {max(calories)} calories"
    )
    weeks = [[*basics, *rng.sample(proteins, 2), *rng.sample(vegetables, 3)] for _ in range(DRAWS)]
    yield f"{len(basics)} basics, 2 proteins and 3 vegetables: {spread([len(cook.ideas(week)) for week in weeks])}"
    halves = [rng.sample(pantry, len(pantry) // 2) for _ in range(DRAWS)]
    yield f"Any {len(pantry) // 2}: {spread([len(cook.ideas(half)) for half in halves])}"
    without = {item: len(cook.ideas(set(pantry) - {item})) for item in basics}
    for item in sorted(without, key=without.__getitem__)[:3]:
        yield f"Without {item}: {without[item]} ideas"
