"""Tests for the pantry table: one name, one item."""

import pytest

from meals.items import TableError, load_items, read_items
from meals.matcher import match
from meals.names import words_file


def test_every_name_in_the_table_finds_its_item() -> None:
    table = load_items()
    assert {name: item for name, item in table.names.items() if match(name).items != (item,)} == {}


def test_a_name_cannot_mean_two_items() -> None:
    with pytest.raises(TableError, match="can't mean both"):
        read_items('[baking]\n"chocolate chips" = ["chocolate morsels"]\ncandy = ["Chocolate Morsel"]')


def test_an_item_cannot_be_on_two_shelves() -> None:
    with pytest.raises(TableError, match="two shelves"):
        read_items("[herb]\nmint = []\n[spice]\nmint = []")


def test_an_unknown_shelf_is_refused() -> None:
    with pytest.raises(TableError, match="unknown shelf"):
        read_items("[more]\nmint = []")


def test_the_word_lists_only_name_real_items_and_shelves() -> None:
    table, words = load_items(), words_file()
    named = [*words["front"]["colors_matter"], *words["flavored"].values()]
    assert [item for item in named if item not in table] == []
    shelves = {shelf for listed in words["ignore_on"].values() for shelf in listed}
    assert shelves <= set(table.shelf.values())
