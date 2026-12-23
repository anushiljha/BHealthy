"""From an ingredient's name to a pantry item, or to nothing when it isn't sure.

A wrong item is worse than a missed one: a missed name only hides something, while a
wrong one claims you have what you don't. So the steps go from certain to likely, the
first that works wins, and the last one has to earn it:

1. The name as written.
2. The name without words that don't change what you'd buy.
3. The last words of the name, if the words before them are safe to ignore.

Anything else stays an item of its own that no pantry holds.
"""

from __future__ import annotations

import re
from dataclasses import dataclass
from enum import StrEnum
from functools import cache
from itertools import combinations

from .items import ItemTable, load_items
from .names import plain, replace_words, words_file

# "juice of lemon" and "lemon, juice of" both mean buying a lemon.
_PART = r"(?:(?:grated|finely grated|strained) )?(?:juice|zest|rind|peel)(?: only)?"
_PARTS = rf"{_PART}(?: and {_PART})?"
_PART_AFTER = re.compile(rf"^(?P<whole>.+?) {_PARTS} of(?: only)?$")
_PART_BEFORE = re.compile(rf"^{_PARTS} of (?:\d+ )?(?P<whole>.+)$")
# "head of cabbage", "3 cloves of garlic"
_COUNT_OF = re.compile(r"^(?:\d+ )?(?:head|bulb|clove|bunch|stalk|sprig|slice|piece|can|jar|package|ear) of (?P<whole>.+)$")
# What follows these describes the item or offers another one.
_ASIDE = re.compile(r" (?:with|in|without|from|for|or|such as) ")
# "9 inch pie shell", "2 percent fat milk"
_MEASURE = re.compile(r"\b\d+ (?:percent )?(?:inch|ounce|oz|minute|fat)\b")
_SALT_AND_PEPPER = re.compile(r"^(?:.* )?salt and (?:.* )?(?:pepper|peppercorn)$")
# Every way to drop this many words is 256 tries. Real names have fewer; past it, all go
# at once.
_MOST_OPTIONAL = 8


class How(StrEnum):
    TABLE = "table"
    CLEANED = "cleaned"
    LAST_WORDS = "last words"
    OWN = "own"


@dataclass(frozen=True)
class Match:
    items: tuple[str, ...]  # the pantry items, or nothing when it isn't one
    name: str  # the name as the matcher read it
    how: How


def _split_brackets(name: str) -> tuple[str, str]:
    """ "karela (bitter gourd)" is karela, and bitter gourd is another try at it."""
    inside = " ".join(re.findall(r"\(([^)]*)\)?", name))
    return re.sub(r"\([^)]*\)?", " ", name), inside


class Matcher:
    def __init__(self, table: ItemTable, words: dict) -> None:
        self.table = table
        ignore, front = words["ignore"], words["front"]
        self.ignored = frozenset(ignore["words"].split())
        self.ignored_on = {word: frozenset(shelves) for word, shelves in words["ignore_on"].items()}
        # Longest first, so "no salt added" goes before "no salt".
        self.phrases = sorted((*ignore["claims"], *ignore["brands"]), key=lambda phrase: -len(phrase))
        self.colors = frozenset(front["colors"].split())
        self.colors_matter = frozenset(front["colors_matter"])
        self.flavors_ok = tuple(front["flavors_ok"])
        self.never = frozenset(front["never"])
        self.animals = frozenset(front["animals"].split())
        self.flavored = words["flavored"]
        self.dishes = frozenset(words["whole"]["dishes"].split())
        self._seen: dict[str, Match] = {}

    def match(self, name: str) -> Match:
        if name not in self._seen:
            outside, inside = _split_brackets(name)
            found = self._match(plain(outside))
            if not found.items and inside:
                other = self._match(plain(inside))
                found = other if other.items else found
            self._seen[name] = found
        return self._seen[name]

    def _match(self, name: str) -> Match:
        if item := self.table.names.get(name):
            return Match((item,), name, How.TABLE)
        if _SALT_AND_PEPPER.match(name):
            return Match(("salt", "black pepper"), name, How.CLEANED)
        for pattern in (_PART_BEFORE, _PART_AFTER, _COUNT_OF):
            if (found := pattern.match(name)) and (item := self._cleaned(found["whole"])):
                return Match((item,), name, How.CLEANED)
        main = self._main_part(name)
        if item := self._cleaned(name) or self._cleaned(main):
            return Match((item,), name, How.CLEANED)
        if item := self._last_words(self._without_phrases(main).split()):
            return Match((item,), name, How.LAST_WORDS)
        return Match((), name, How.OWN)

    def _main_part(self, name: str) -> str:
        """The name up to a "with" or an "in", unless it's a dish that needs the rest."""
        main, *rest = _ASIDE.split(name, maxsplit=1)
        return name if rest and rest[0].split()[-1] in self.dishes else main

    def _without_phrases(self, name: str) -> str:
        """The name without label claims and brands, unless nothing would be left."""
        for phrase in self.phrases:
            name = replace_words(name, phrase, "") or name
        return " ".join(_MEASURE.sub(" ", name).split()) or name

    def _cleaned(self, name: str) -> str | None:
        return self._dropping(name.split()) or self._dropping(self._without_phrases(name).split())

    def _dropping(self, words: list[str]) -> str | None:
        """Look a name up with as few words dropped as possible."""
        optional = [i for i, word in enumerate(words) if self._may_go(word)]
        few = len(optional) <= _MOST_OPTIONAL
        for count in range(len(optional) + 1) if few else (0, len(optional)):
            for gone in combinations(optional, count):
                item = self.table.names.get(" ".join(word for i, word in enumerate(words) if i not in gone))
                if item and all(self._may_go(words[i], item) for i in gone):
                    return item
        return None

    def _may_go(self, word: str, item: str | None = None) -> bool:
        """Whether dropping a word leaves the same item; for no item yet, whether it ever could."""
        if word in self.ignored_on:
            return item is None or self.table.shelf[item] in self.ignored_on[word]
        return word in self.ignored or word.isdigit()

    def _last_words(self, words: list[str]) -> str | None:
        for start in range(1, len(words)):
            item = self._dropping(words[start:])
            if item:
                return self._behind(words[:start], words[start:], item)
        return None

    def _behind(self, front: list[str], tail: list[str], item: str) -> str | None:
        """The item once the words in front of it are accounted for, or None if they change it."""
        front = [word for word in front if not self._may_go(word, item)]
        known = self.table.words[item]
        if any(word in self.never or (word in self.animals and word not in known) for word in front):
            return None
        harmless = known if item in self.colors_matter else known | self.colors
        if all(word in harmless for word in front):
            return item
        if tail[-1] in self.flavored:
            return self.flavored[tail[-1]]
        return item if f" {' '.join(tail)}".endswith(tuple(f" {ending}" for ending in self.flavors_ok)) else None


@cache
def default_matcher() -> Matcher:
    return Matcher(load_items(), words_file())


def match(name: str) -> Match:
    """Match one name against the table in this folder."""
    return default_matcher().match(name)
