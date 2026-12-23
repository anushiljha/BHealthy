"""Tests for names.py: different spellings of a name come out the same."""

import pytest

from meals.names import plain, replace_words, singular, words_file


@pytest.mark.parametrize(
    ("written", "read"),
    [
        ("Fresh JALAPEÑO Peppers", "fresh jalapeno pepper"),
        ("confectioners' sugar", "confectioner sugar"),
        ("Campbell\u2019s tomato soup", "campbell tomato soup"),
        ("half & half", "half and half"),
        ("half-and-half", "half and half"),
        ("bread crumbs", "breadcrumb"),
        ("green chillies", "green chili"),
        ("dried chiles", "dried chili"),
        ("bay leaves", "bay leaf"),
        ("potatoes", "potato"),
        ("  2%   milk ", "2 milk"),
        ("", ""),
    ],
)
def test_plain(written: str, read: str) -> None:
    assert plain(written) == read


@pytest.mark.parametrize("word", ["asparagus", "swiss", "couscous", "molasses", "gas", "schnapps"])
def test_words_that_only_look_plural_stay(word: str) -> None:
    assert singular(word) == word


def test_reading_a_name_twice_changes_nothing() -> None:
    for name in ("Hershey's Semi-Sweet Chocolate Chips", "ajies dulces", "chick peas", "corn flour"):
        assert plain(plain(name)) == plain(name)


def test_replacing_never_touches_part_of_a_word() -> None:
    assert replace_words("egg and eggplant", "egg", "") == "and eggplant"


def _word_lists() -> dict[str, list[str]]:
    words = words_file()
    return {
        "ignore.words": words["ignore"]["words"].split(),
        "ignore.claims": words["ignore"]["claims"],
        "ignore.brands": words["ignore"]["brands"],
        "ignore_on": list(words["ignore_on"]),
        "front.colors": words["front"]["colors"].split(),
        "front.flavors_ok": words["front"]["flavors_ok"],
        "front.never": words["front"]["never"],
        "front.animals": words["front"]["animals"].split(),
        "flavored": list(words["flavored"]),
        "whole.dishes": words["whole"]["dishes"].split(),
        "spelling": list(words["spelling"].values()),
        "pairs": list(words["pairs"].values()),
    }


@pytest.mark.parametrize("listed", _word_lists())
def test_every_listed_word_is_written_as_names_come_out(listed: str) -> None:
    """Otherwise it would sit in the list and never match anything."""
    assert [word for word in _word_lists()[listed] if plain(word) != word] == []
