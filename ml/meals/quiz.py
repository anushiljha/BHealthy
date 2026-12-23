"""Does the score know what people cook? A quiz on meals it has never seen.

Take a real ingredient out of a meal, put it next to another food of the same role, and
see which one the score prefers for the rest of the meal. The other food is drawn by how
often recipes use it, so knowing what's common doesn't help. 50% is a coin toss.

Meals are split by their ingredient list: eight tenths to count pairs in, one to choose
settings on and one for the quiz. Recipes with the same list always land together.
"""

from __future__ import annotations

import hashlib
import random
from collections.abc import Callable, Iterator, Sequence
from dataclasses import dataclass

import numpy as np

from .items import load_items
from .pairings import FEWEST_TOGETHER, SMOOTHING, Pairings, count, load_roles
from .sources import Meal

ASKED = ("vegetable", "base", "flavor")
SMOOTHINGS = (0.5, 1.0, 2.0, 5.0, 20.0, 50.0)
VECTOR_SIZES = (16, 32, 64, 128)
FEWEST_ITEMS = 4  # a shorter meal has too little left to judge by

# How much a judge likes an item (first) with the rest of the meal (second).
Judge = Callable[[int, np.ndarray], float]


@dataclass(frozen=True)
class Question:
    source: str
    role: str
    real: int
    other: int
    rest: np.ndarray


@dataclass(frozen=True)
class Result:
    asked: int
    right: float
    margin: float  # half the width of a 95% interval

    def __str__(self) -> str:
        return f"{self.right:.1%} ±{self.margin:.1%}" if self.asked else "-"


def tenth(meal: Meal) -> int:
    """Which tenth of the meals this one is in: 0 to 7 to learn from, 8 to tune, 9 to test."""
    return int(hashlib.sha256("|".join(sorted(meal.items)).encode()).hexdigest(), 16) % 10


def split(meals: Sequence[Meal]) -> tuple[list[Meal], list[Meal], list[Meal]]:
    learn, tune, test = [], [], []
    for meal in meals:
        part = tenth(meal)
        (learn if part < 8 else tune if part == 8 else test).append(meal)
    return learn, tune, test


def ask(meals: Sequence[Meal], known: Pairings, seed: int) -> list[Question]:
    """One question for each role a meal fills, for meals with a main protein."""
    rng = random.Random(seed)
    shelf = load_items().shelf
    staples = {known.place[item] for item in known.items if shelf[item] == "staple"}
    roles = {role: [known.place[item] for item in items] for role, items in load_roles().items()}
    proteins = set(roles["protein"])
    questions = []
    for meal in meals:
        used = sorted(known.place[item] for item in meal.items)
        if len(used) < FEWEST_ITEMS or proteins.isdisjoint(used):
            continue
        for role in ASKED:
            real = [item for item in roles[role] if item in used]
            others = [item for item in roles[role] if item not in used and known.seen[item]]
            if not real or not others:
                continue
            out = rng.choice(real)
            rest = [item for item in used if item != out and item not in staples]
            if rest:
                other = rng.choices(others, weights=[int(known.seen[item]) for item in others])[0]
                questions.append(Question(meal.source, role, out, other, np.array(rest)))
    return questions


def score(questions: Sequence[Question], judge: Judge) -> Result:
    """How often the judge likes the real item better. A tie counts as half."""
    if not questions:
        return Result(0, 0, 0)
    better = np.array([judge(q.real, q.rest) - judge(q.other, q.rest) for q in questions])
    points = (better > 0) + 0.5 * (better == 0)
    return Result(len(points), points.mean(), 1.96 * points.std() / len(points) ** 0.5)


def by_average(table: np.ndarray, only: frozenset[int] | None = None) -> Judge:
    """Judge by the average of an item's row over the rest of the meal, or over some of it."""

    def judge(item: int, rest: np.ndarray) -> float:
        counted = [other for other in rest if other in only] if only is not None else rest
        return float(table[item, counted].mean()) if len(counted) else 0.0

    return judge


def vectors(fit: np.ndarray, size: int) -> np.ndarray:
    """How alike two items are once each is squeezed into a few numbers, the usual way to
    learn a food's "meaning" from the company it keeps."""
    left, strength, _ = np.linalg.svd(np.maximum(fit, 0))
    places = left[:, :size] * np.sqrt(strength[:size])
    places /= np.linalg.norm(places, axis=1, keepdims=True) + 1e-9
    return places @ places.T


def average_over_roles(questions: Sequence[Question], judge: Judge) -> float:
    return float(np.mean([score([q for q in questions if q.role == role], judge).right for role in ASKED]))


def report(meals: Sequence[Meal]) -> Iterator[str]:
    learn, tune, test = split(meals)
    known = count(learn)
    yield f"{len(meals):,} meals: {len(learn):,} to learn from, {len(tune):,} to tune on, {len(test):,} for the quiz"

    practice = ask(tune, known, seed=1)
    yield "\nSmoothing, on the meals to tune on"
    for value in SMOOTHINGS:
        used = "  <- used" if value == SMOOTHING else ""
        yield f"  {value:>5} {average_over_roles(practice, by_average(known.fit(value))):.1%}{used}"
    fit = known.fit()
    phone, neutral = known.without_rare().fit(), np.where(known.together < FEWEST_TOGETHER, 0, fit)
    yield (
        f"Pairs seen under {FEWEST_TOGETHER} times: counted as never seen {average_over_roles(practice, by_average(phone)):.1%}, "
        f"as neutral {average_over_roles(practice, by_average(neutral)):.1%}"
    )
    sizes = {size: average_over_roles(practice, by_average(vectors(fit, size))) for size in VECTOR_SIZES}
    size = max(sizes, key=sizes.__getitem__)
    yield "Vector size: " + ", ".join(f"{one} {right:.1%}" for one, right in sizes.items()) + f"; {size} is used"

    judges: dict[str, Judge] = {
        "popularity": lambda item, rest: float(known.seen[item]),
        "protein only": by_average(fit, frozenset(known.place[item] for item in load_roles()["protein"])),
        "everything": by_average(fit),
        "on the phone": by_average(phone),
        "vectors": by_average(vectors(fit, size)),
    }
    questions = ask(test, known, seed=2)
    for title, sources in (("All meals", {"food_com", "indian"}), ("The Indian set alone", {"indian"})):
        yield f"\n{title}: picking the real one\n{'':<10}{'asked':>7}" + "".join(f"{name:>15}" for name in judges)
        for role in ASKED:
            asked = [q for q in questions if q.role == role and q.source in sources]
            yield f"{role:<10}{len(asked):>7,}" + "".join(f"{score(asked, judge)!s:>15}" for judge in judges.values())
