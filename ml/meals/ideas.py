"""Meal ideas from what's at home: a protein, a style, a base and a vegetable.

The styles are written by hand. Which protein suits which style, and which base and
vegetables go with them, is counted from real meals. The phone puts its ideas together
the same way, from the counts in its file.
"""

from __future__ import annotations

import math
from collections.abc import Iterable, Iterator, Sequence
from dataclasses import dataclass
from functools import cached_property
from itertools import combinations
from pathlib import Path
from statistics import median

import numpy as np

from .items import ItemTable, load_items
from .matcher import Matcher
from .names import plain
from .pairings import Pairings, count, load_roles
from .sources import Meal, Nutrition, read_meals, read_nutrition, read_sample
from .styles import Foods, Serving, Style, fill, load_foods, load_styles

# Always at home, so nobody has to list them: whole shelves, and three more.
ASSUMED_SHELVES = ("staple", "herb", "spice")
ASSUMED_TOO = ("butter", "cornstarch", "sesame oil")

# A protein and a style go together once this many real meals do it.
FEWEST_MEALS = 10
# A meal is in a style when it has this much of what the style needs, and two things at least.
ENOUGH_NEEDS = 0.75
VEGETABLES_SHOWN = 3
# Minutes past this are a party or a slow cooker, not what the idea takes.
LONGEST = 90

# Calories in what isn't counted one by one: the vegetables, onion, tomato and thin sauces.
THE_REST = 50
# Closer than this would claim more than anyone knows about a home-cooked plate.
NEAREST = 50

# The order, in the units of fit. Set by hand: only your own choices could tune them.
SAME_PROTEIN, SAME_STYLE = 0.45, 0.6  # off for each time the list already has it
PER_GRAM = 0.005  # for protein past the first 25 g
PER_MINUTE = 0.003  # off for time past the first 30 minutes


@dataclass(frozen=True)
class Backing:
    """The real meals behind a protein in a style."""

    meals: int
    minutes: int  # the middle of what they state, or 0 when none do


@dataclass(frozen=True)
class Idea:
    protein: Serving
    style: Style
    base: Serving
    servings: tuple[tuple[Serving, int], ...]  # each food the protein is counted from, and its grams
    vegetables: tuple[str, ...]  # best first; any one will do
    uses: tuple[str, ...]  # what fills each of the style's needs, in their order
    missing: tuple[str, ...]  # those of `uses` that aren't at home
    nice: tuple[str, ...]  # what's at home of the style's extras
    fit: float  # how well it all goes together; 0 is chance
    extras: tuple[Serving, ...]  # what else is counted for the calories
    grams: float  # of protein, from `servings` alone
    calories: float
    backing: Backing

    @property
    def title(self) -> str:
        words = {"style": self.style.name, "protein": self.protein.name, "vegetable": self.vegetables[0], "base": self.base.phrase}
        title = fill(self.style.words_for(self.protein.item)[0], words)
        return title[0].upper() + title[1:]

    @property
    def how(self) -> str:
        words = {options[0]: used for options, used in zip(self.style.needs, self.uses, strict=True)}
        how = fill(self.style.words_for(self.protein.item)[1], {**words, "protein": self.protein.name})
        if self.protein.item in self.style.adds:  # the style says it all
            return how
        return " ".join(part for part in (self.protein.before, how, self.protein.after) if part)

    @property
    def rough_calories(self) -> int:
        return NEAREST * round(self.calories / NEAREST)

    @property
    def points(self) -> float:
        slow = max(self.backing.minutes - 30, 0)
        return self.fit + PER_GRAM * (self.grams - 25) - PER_MINUTE * slow


@dataclass(frozen=True)
class Cook:
    """Everything an idea is made from, apart from the pantry. `learn` counts one from real
    meals, and the phone's file holds one."""

    table: ItemTable
    assumed: frozenset[str]  # always at home
    roles: dict[str, tuple[str, ...]]
    foods: Foods
    nutrition: dict[str, Nutrition]  # by USDA's name
    styles: tuple[Style, ...]
    known: Pairings
    backing: dict[tuple[str, str], Backing]  # by protein and style, for those that go together

    @cached_property
    def fit(self) -> np.ndarray:
        return self.known.fit()

    def _fits(self, item: str, others: Iterable[str]) -> float:
        place = self.known.place
        return float(self.fit[place[item], [place[other] for other in others]].mean())

    def ideas(self, have: Iterable[str], avoid: Iterable[str] = (), may_miss: int = 0) -> list[Idea]:
        """Every idea this pantry can make, or could with `may_miss` more things, best first."""
        never = frozenset(avoid)
        home = (self.assumed | set(have)) - never
        found = []
        for protein in self.foods.proteins.values():
            for style in self.styles:
                if protein.item in home and (backing := self.backing.get((protein.item, style.name))):
                    idea = self._idea(protein, style, backing, home, never)
                    if idea and len(idea.missing) <= may_miss and idea.fit >= 0:
                        found.append(idea)
        return in_order(found)

    def _idea(self, protein: Serving, style: Style, backing: Backing, home: frozenset[str], never: frozenset[str]) -> Idea | None:
        uses = []
        for options in style.needs:
            allowed = [item for item in options if item not in never]
            if not allowed:
                return None
            uses.append(next((item for item in allowed if item in home), allowed[0]))
        tasted = [item for item in dict.fromkeys((protein.item, *uses)) if self.table.shelf[item] != "staple"]
        bases = [base for base in style.bases if base in home]
        if not bases:
            return None
        base = self.foods.bases[max(bases, key=lambda item: self._fits(item, tasted))]
        rest = [*tasted, base.item]
        vegetables = {item: self._fits(item, rest) for item in self.roles["vegetable"] if item in home and item not in uses}
        if not vegetables:
            return None
        best = tuple(sorted(vegetables, key=lambda item: (-vegetables[item], item))[:VEGETABLES_SHOWN])
        pairs = [self._fits(one, [other]) for one, other in combinations([*rest, best[0]], 2)]
        added = [(self.foods.proteins[item], grams) for item, grams in style.adds.items() if item != protein.item]
        servings = ((protein, protein.grams), *added, (base, base.grams))
        carriers = [*(["vegetable oil"] if style.oil else []), *dict.fromkeys(uses)]
        extras = tuple(self.foods.extras[item] for item in carriers if item in self.foods.extras)
        eaten = [(self.nutrition[food.usda], grams / 100) for food, grams in servings]
        more = [(self.nutrition[food.usda], food.grams / 100) for food in extras]
        return Idea(
            protein=protein,
            style=style,
            base=base,
            servings=servings,
            vegetables=best,
            uses=tuple(uses),
            missing=tuple(item for item in dict.fromkeys(uses) if item not in home),
            nice=tuple(item for item in style.nice if item in home and item not in uses and item not in best),
            fit=sum(pairs) / len(pairs),
            extras=extras,
            grams=sum(food.protein * hundreds for food, hundreds in eaten),
            calories=THE_REST + sum(food.calories * hundreds for food, hundreds in (*eaten, *more)),
            backing=backing,
        )


def learn(meals: Sequence[Meal], nutrition: dict[str, Nutrition], table: ItemTable | None = None) -> Cook:
    """Count what goes with what, and which protein suits which style."""
    table = table or load_items()
    foods, roles = load_foods(table), load_roles(table)
    styles = load_styles(foods, table)
    about = [main_protein(meal.items, foods, roles, table) for meal in meals]
    return Cook(
        table=table,
        assumed=frozenset(item for item, shelf in table.shelf.items() if shelf in ASSUMED_SHELVES) | set(ASSUMED_TOO),
        roles=roles,
        foods=foods,
        nutrition=nutrition,
        styles=styles,
        known=count(meals, table).without_rare(),
        backing=count_backing(zip(meals, about, strict=True), foods, styles),
    )


def main_protein(items: frozenset[str], foods: Foods, roles: dict[str, tuple[str, ...]], table: ItemTable) -> str | None:
    """The one protein a meal is about, if there is one. An egg or beans only count with
    no meat, fish or tofu around, and an egg not at all where it holds things together."""
    proteins = {item for item in items.intersection(roles["protein"]) if items.isdisjoint(foods.binds.get(item, ()))}
    first = {item for item in proteins if item != "egg" and table.shelf[item] != "legume"}
    main = first or proteins
    return next(iter(main)) if len(main) == 1 else None


def count_backing(meals: Iterable[tuple[Meal, str | None]], foods: Foods, styles: Sequence[Style]) -> dict[tuple[str, str], Backing]:
    """How many real meals back each protein in each style, for those with enough. Each meal
    comes with the protein it's about."""
    cooked: dict[str, list[Meal]] = {}
    for meal, main in meals:
        if main:
            cooked.setdefault(main, []).append(meal)
    backing = {}
    for style in styles:
        in_style = {main: [meal for meal in some if is_in_style(meal, style)] for main, some in cooked.items()}
        for protein in foods.proteins:
            found = in_style.get(protein, [])
            if len(found) < FEWEST_MEALS:
                found = [meal for member in foods.family_of(protein) for meal in in_style.get(member, [])]
            if len(found) >= FEWEST_MEALS:
                minutes = [meal.minutes for meal in found if 5 <= meal.minutes <= LONGEST]
                backing[protein, style.name] = Backing(len(found), round(median(minutes)) if minutes else 0)
    return backing


def is_in_style(meal: Meal, style: Style) -> bool:
    enough = max(math.ceil(ENOUGH_NEEDS * len(style.needs)), min(2, len(style.needs)))
    return sum(not meal.items.isdisjoint(options) for options in style.needs) >= enough


def in_order(ideas: Iterable[Idea]) -> list[Idea]:
    """Best first, but each protein and style steps back once it's been shown."""
    left = sorted(ideas, key=lambda idea: (-idea.points, idea.title))
    shown: dict[str, int] = {}
    order = []
    while left:
        best = max(
            left,
            key=lambda idea: (
                idea.points - SAME_PROTEIN * shown.get(idea.protein.item, 0) - SAME_STYLE * shown.get(idea.style.name, 0)
            ),
        )
        left.remove(best)
        order.append(best)
        for name in (best.protein.item, best.style.name):
            shown[name] = shown.get(name, 0) + 1
    return order


def covered_by(name: str, matcher: Matcher) -> frozenset[str]:
    """Every item a never-eat food covers: "beef" is ground beef, beef broth and the rest.
    Too many is the safe side."""
    word = f" {plain(name)} "
    named = {item for item in matcher.table.shelf if word in f" {plain(item)} "}
    return named | set(matcher.match(name).items)


def read_pantry(path: Path) -> list[str]:
    """One food a line; anything after a # is a note."""
    lines = (line.partition("#")[0].strip() for line in path.read_text(encoding="utf-8").splitlines())
    return [line for line in lines if line]


def lines(ideas: Sequence[Idea], start: int = 1) -> Iterator[str]:
    for number, idea in enumerate(ideas, start):
        first, *others = idea.vegetables
        time = f" · usually {idea.backing.minutes} min" if idea.backing.minutes else ""
        amounts = [food.say(grams) for food, grams in idea.servings]
        yield f"{number:>3}. {idea.title}" + (f"  (needs {', '.join(idea.missing)})" if idea.missing else "")
        if others:
            yield f"     or with {', or '.join(others)}"
        yield f"     {', '.join(amounts)} · about {idea.grams:.0f} g protein{time} · {idea.backing.meals:,} real meals like it"
        counted = f", counting {' and '.join(food.say() for food in idea.extras)}" if idea.extras else ""
        yield f"     Roughly {idea.rough_calories} calories{counted}"
        yield f"     {idea.how}"
        if idea.nice:
            yield f"     Nice with {', '.join(idea.nice)}."
        yield ""


def load_cook(folder: Path | None) -> Cook:
    """Count one from the downloads in a folder, or from the repo's sample when there's none."""
    if folder is None:
        return learn(*read_sample())
    return learn(read_meals(folder), read_nutrition(folder, load_foods().usda))
