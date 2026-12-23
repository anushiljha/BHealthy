"""The pantry items: about 500 things you'd put on a shopping list, and what else they're called."""

from __future__ import annotations

import tomllib
from dataclasses import dataclass
from functools import cache
from pathlib import Path

from .names import HERE, plain

SHELVES = (
    "staple", "baking", "dairy", "protein", "legume", "grain", "vegetable", "fruit", "nut", "herb", "spice", "sauce", "drink",
)


class TableError(ValueError):
    """The table says two things at once, or something no shelf has a place for."""


@dataclass(frozen=True)
class ItemTable:
    shelf: dict[str, str]  # item -> its shelf
    names: dict[str, str]  # every plain name -> its item
    words: dict[str, frozenset[str]]  # item -> every word it goes by

    def __contains__(self, item: str) -> bool:
        return item in self.shelf


def read_items(text: str) -> ItemTable:
    """Build the table from TOML: one section per shelf, each item with its other names."""
    shelf: dict[str, str] = {}
    names: dict[str, str] = {}
    for shelf_name, items in tomllib.loads(text).items():
        if shelf_name not in SHELVES:
            raise TableError(f"unknown shelf: {shelf_name}")
        for item, others in items.items():
            if item in shelf:
                raise TableError(f"{item} is on two shelves: {shelf[item]} and {shelf_name}")
            shelf[item] = shelf_name
            for name in (item, *others):
                key = plain(name)
                owner = names.setdefault(key, item)
                if owner != item:
                    raise TableError(f'"{name}" can\'t mean both {owner} and {item}')
    words: dict[str, set[str]] = {item: set() for item in shelf}
    for key, item in names.items():
        words[item].update(key.split())
    return ItemTable(shelf, names, {item: frozenset(found) for item, found in words.items()})


@cache
def load_items(path: Path = HERE / "items.toml") -> ItemTable:
    return read_items(path.read_text(encoding="utf-8"))
