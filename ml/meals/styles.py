"""The hand-written half of an idea: the styles, and a serving of each food they're made of."""

from __future__ import annotations

import re
import tomllib
from collections.abc import Iterable
from dataclasses import dataclass, field
from pathlib import Path

from .items import ItemTable, load_items
from .names import HERE

TITLE = "{style} {protein} with {vegetable}, {base}"
_BLANK = re.compile(r"\{([^{}]+)\}")


def fill(text: str, words: dict[str, str]) -> str:
    """Put words in a text's blanks. str.format can't, since some names have a space."""
    return _BLANK.sub(lambda blank: words[blank[1]], text)


def blanks(text: str) -> set[str]:
    return set(_BLANK.findall(text))


@dataclass(frozen=True)
class Style:
    name: str
    needs: tuple[tuple[str, ...], ...]  # one of each group, the usual one first
    nice: tuple[str, ...]
    bases: tuple[str, ...]
    how: str
    title: str = TITLE
    oil: bool = True  # whether it's cooked in a spoon of oil that `needs` doesn't mention
    adds: dict[str, int] = field(default_factory=dict)  # grams of a protein the style brings
    alone_how: str = ""  # when what it brings is the only protein
    alone_title: str = ""

    def words_for(self, protein: str) -> tuple[str, str]:
        """The title and the how-to, before their blanks are filled."""
        if protein in self.adds:
            return self.alone_title or self.title, self.alone_how
        return self.title, self.how

    @property
    def unfillable(self) -> set[str]:
        """Blanks in its words that no idea has anything for."""
        titles = blanks(self.title) | blanks(self.alone_title)
        hows = blanks(self.how) | blanks(self.alone_how)
        return (titles - {"style", "protein", "vegetable", "base"}) | (hows - {"protein", *(options[0] for options in self.needs)})


@dataclass(frozen=True)
class Serving:
    item: str
    grams: int
    usda: str
    name: str = ""  # a protein's name in a title
    phrase: str = ""  # a base's place in one: "over rice"
    amount: str = ""
    each: int = 0  # grams of one, for food that's counted
    before: str = ""  # what a protein needs ahead of the style's steps
    after: str = ""  # and how to tell that it's done

    def say(self, grams: int | None = None) -> str:
        """The serving in words, or this much of it: "4 eggs (200 g)"."""
        grams = grams or self.grams
        if self.each:
            number = grams // self.each
            return f"{number} {self.item if number == 1 else self.name} ({grams} g)"
        return fill(self.amount, {"grams": str(grams)})


@dataclass(frozen=True)
class Foods:
    proteins: dict[str, Serving]
    bases: dict[str, Serving]
    extras: dict[str, Serving]  # what else carries calories worth counting
    families: dict[str, tuple[str, ...]]
    binds: dict[str, frozenset[str]]  # a food, and what it only holds together

    @property
    def usda(self) -> set[str]:
        """Every USDA food the servings are read from."""
        return {food.usda for kind in (self.proteins, self.bases, self.extras) for food in kind.values()}

    def family_of(self, protein: str) -> tuple[str, ...]:
        return next((family for family in self.families.values() if protein in family), (protein,))


def _known(items: Iterable[str], table: ItemTable, where: str) -> None:
    if unknown := sorted({item for item in items if item not in table}):
        raise ValueError(f"{where}: not in the pantry table: {', '.join(unknown)}")


def load_foods(table: ItemTable | None = None, path: Path = HERE / "foods.toml") -> Foods:
    table = table or load_items()
    data = tomllib.loads(path.read_text(encoding="utf-8"))
    kinds = {}
    for kind in ("proteins", "bases", "extras"):
        _known(data[kind], table, f"{path.name}, {kind}")
        kinds[kind] = {
            item: Serving(**{"item": item, "name": item, **card}) for item, card in data[kind].items()
        }
    for kind in ("families", "binds"):
        _known((item for members in data[kind].values() for item in members), table, f"{path.name}, {kind}")
    families = {name: tuple(members) for name, members in data["families"].items()}
    binds = {item: frozenset(others) for item, others in data["binds"].items()}
    return Foods(**kinds, families=families, binds=binds)


def load_styles(foods: Foods | None = None, table: ItemTable | None = None, path: Path = HERE / "styles.toml") -> tuple[Style, ...]:
    table = table or load_items()
    foods = foods or load_foods(table)
    styles = []
    for name, card in tomllib.loads(path.read_text(encoding="utf-8")).items():
        alone = card.pop("alone", {})
        groups = tuple(tuple(options) for options in card["needs"])
        lists = {"needs": groups, "nice": tuple(card["nice"]), "bases": tuple(card["bases"])}
        style = Style(name=name, **{**card, **lists}, alone_how=alone.get("how", ""), alone_title=alone.get("title", ""))
        where = f"{path.name}, {name}"
        _known((*(item for options in groups for item in options), *style.nice, *style.adds), table, where)
        if missing := [item for item in style.bases if item not in foods.bases]:
            raise ValueError(f"{where}: no serving in foods.toml for {', '.join(missing)}")
        if missing := [item for item in style.adds if item not in foods.proteins]:
            raise ValueError(f"{where}: no serving in foods.toml for {', '.join(missing)}")
        if odd := style.unfillable:
            raise ValueError(f"{where}: nothing fills {', '.join(sorted(odd))}")
        if bool(style.adds) != bool(style.alone_how):
            raise ValueError(f"{where}: `adds` and `alone` go together")
        styles.append(style)
    return tuple(styles)
