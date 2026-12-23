"""What goes with what: how often two foods share a meal, against how often they would by chance."""

from __future__ import annotations

import tomllib
from collections.abc import Iterable
from dataclasses import dataclass, replace
from functools import cached_property
from pathlib import Path

import numpy as np

from .items import ItemTable, load_items
from .names import HERE
from .sources import Meal

# Added to both counts, so a pair seen once or twice says little. quiz.py compares it
# with other values.
SMOOTHING = 2.0
# Pairs seen less often than this stay out of the phone's file, to keep it small.
FEWEST_TOGETHER = 5


@dataclass(frozen=True)
class Pairings:
    items: tuple[str, ...]  # what each row and column of `together` stands for
    meals: int
    together: np.ndarray  # meals that use both items; on the diagonal, meals that use the item

    @cached_property
    def place(self) -> dict[str, int]:
        return {item: i for i, item in enumerate(self.items)}

    @property
    def seen(self) -> np.ndarray:
        return self.together.diagonal()

    def fit(self, smoothing: float = SMOOTHING) -> np.ndarray:
        """How well each two items go together: 0 is chance, above is better, below is worse."""
        seen = self.seen.astype(float)  # two common items multiplied don't fit a 32-bit count
        by_chance = np.outer(seen, seen) / max(self.meals, 1)
        fit = np.log((self.together + smoothing) / (by_chance + smoothing))
        np.fill_diagonal(fit, 0)
        return fit

    def without_rare(self, fewest: int = FEWEST_TOGETHER) -> Pairings:
        """The same counts as the phone's file has them, where a rare pair is one never seen."""
        return replace(self, together=np.where(self.together < fewest, 0, self.together))

    def partners(self, foods: Iterable[str], among: Iterable[str]) -> list[tuple[str, float]]:
        """The items that go with all these foods, best first, and how many times as often as
        by chance they're used together."""
        rows = [self.place[food] for food in foods]
        fit = self.fit()[rows].mean(axis=0)
        others = [item for item in among if self.place[item] not in rows and self.seen[self.place[item]]]
        return sorted(((item, float(np.exp(fit[self.place[item]]))) for item in others), key=lambda pair: (-pair[1], pair[0]))


def count(meals: Iterable[Meal], table: ItemTable | None = None) -> Pairings:
    items = tuple(sorted((table or load_items()).shelf))
    place = {item: i for i, item in enumerate(items)}
    together = np.zeros((len(items), len(items)), dtype=np.int32)
    total = 0
    for meal in meals:
        used = [place[item] for item in meal.items]
        together[np.ix_(used, used)] += 1
        total += 1
    return Pairings(items, total, together)


def load_roles(table: ItemTable | None = None, path: Path = HERE / "roles.toml") -> dict[str, tuple[str, ...]]:
    """The items that can be the protein, the vegetable, the base or the flavor of a meal."""
    table = table or load_items()
    roles = {}
    for role, rule in tomllib.loads(path.read_text(encoding="utf-8")).items():
        also, never = rule.get("also", []), rule.get("not", [])
        if unknown := [item for item in (*also, *never) if item not in table]:
            raise ValueError(f"roles.toml, {role}: not in the pantry table: {', '.join(unknown)}")
        on_shelves = {item for item, shelf in table.shelf.items() if shelf in rule.get("shelves", [])}
        roles[role] = tuple(sorted((on_shelves | set(also)) - set(never)))
    return roles
