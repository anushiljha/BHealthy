"""Tests for the matcher: what it finds, and above all what it leaves alone."""

import pytest

from meals.matcher import How, match


def items(name: str) -> str:
    return " + ".join(match(name).items)


@pytest.mark.parametrize(
    ("name", "item"),
    [
        ("red onion", "onion"),
        ("large eggs", "egg"),
        ("boneless skinless chicken breast halves", "chicken breast"),
        ("lemon, juice of", "lemon"),
        ("limes, juice and zest of", "lime"),
        ("juice of 1 lemon", "lemon"),
        ("head of cabbage", "cabbage"),
        ("tuna in olive oil", "tuna"),
        ("salt & freshly ground black pepper", "salt + black pepper"),
        ("no-salt-added diced tomatoes", "canned tomatoes"),
        ("part-skim ricotta cheese", "ricotta"),
        ("9-inch pie shell", "pie crust"),
        ("Hershey's cocoa", "cocoa powder"),
        ("karela (bitter gourd)", "gourd"),
        ("unknown thing (besan)", "gram flour"),
        ("blueberry bagels", "bagels"),
        ("key lime yogurt", "flavored yogurt"),
        ("cod fish fillets", "white fish"),
    ],
)
def test_finds(name: str, item: str) -> None:
    assert items(name) == item


@pytest.mark.parametrize(
    ("name", "item"),
    [
        ("whole canned tomatoes", "canned tomatoes"),  # not tomato
        ("unsweetened chocolate squares", "unsweetened chocolate"),  # not chocolate
        ("dried apricot halves", "dried apricots"),  # not apricot
        ("dried split peas", "split peas"),  # not peas
    ],
)
def test_drops_as_few_words_as_it_can(name: str, item: str) -> None:
    assert items(name) == item


def test_a_brand_goes_as_a_whole() -> None:
    assert items("Green Giant corn") == "corn"
    assert items("fresh green beans") == "green beans"


@pytest.mark.parametrize(
    "name",
    [
        "hazelnut butter",  # not butter
        "gluten-free flour",  # not flour
        "grape leaves",  # not grapes
        "dried beef",  # not beef
        "bacon fat",  # not bacon
        "cinnamon rolls",  # not buns
        "pickled mushrooms",  # not mushrooms
        "orange oil",  # not vegetable oil
        "lime curd",  # not yogurt
        "condensed chicken with rice soup",  # not chicken
        "quail eggs",  # not eggs
        "aluminum foil",
        "",
    ],
)
def test_leaves_alone_what_it_is_not_sure_of(name: str) -> None:
    found = match(name)
    assert (found.items, found.how) == ((), How.OWN)


@pytest.mark.parametrize(
    ("name", "never"),
    [
        ("lamb steaks", "beef steak"),
        ("shark steaks", "beef steak"),
        ("turkey ham", "ham"),
        ("beef sausages", "sausage"),
        ("turkey bacon", "bacon"),
        ("chicken sausage", "sausage"),
        ("vegetarian bacon", "bacon"),
        ("vegan butter", "butter"),
        ("goat milk yogurt", "plain yogurt"),
        ("oyster mushrooms", "oysters"),
    ],
)
def test_one_animal_never_turns_into_another(name: str, never: str) -> None:
    assert never not in match(name).items


def test_a_color_changes_nothing_but_a_few_items() -> None:
    assert items("purple cabbage") == "cabbage"
    assert items("golden raisins") == "raisins"
    assert items("black vinegar") == ""
    assert items("black lemon") == ""


def test_dried_matters_on_some_shelves_only() -> None:
    assert items("dried basil") == "basil"
    assert items("dried black beans") == "black beans"
    assert items("dried blueberries") == "dried fruit"
    assert items("dried carrots") == ""


def test_a_very_long_name_ends_quickly() -> None:
    assert items("fresh " * 60 + "onion") == "onion"
    assert items("fresh " * 60 + "zebra") == ""
