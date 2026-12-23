"""Tests for putting ideas together, on made-up meals."""

from pathlib import Path

import pytest

from meals.__main__ import SAMPLE_PANTRY, main
from meals.ideas import Cook, covered_by, in_order, is_in_style, learn, lines, main_protein, read_pantry
from meals.matcher import default_matcher
from meals.names import plain
from meals.sources import Meal, Nutrition, items_of
from meals.styles import load_foods, load_styles
from meals.weeks import report

STYLES = {style.name: style for style in load_styles()}


def cooked(times: int, items: str, minutes: int = 30) -> list[Meal]:
    return [Meal("food_com", frozenset(items.split(", ")), minutes)] * times


MEALS = [
    *cooked(12, "tofu, soy sauce, garlic, ginger, broccoli, rice", 25),
    *cooked(12, "tofu, soy sauce, garlic, ginger, cabbage, egg noodles", 45),
    *cooked(3, "tofu, soy sauce, garlic, ginger, corn, rice", 600),
    *cooked(12, "shrimp, lemon, garlic, butter, peas, pasta"),
    *cooked(9, "shrimp, barbecue sauce, corn, potato"),  # one short of enough
    *cooked(9, "salmon, soy sauce, garlic, ginger, cucumber, rice"),
    *cooked(9, "white fish, soy sauce, garlic, ginger, cucumber, rice"),
    *cooked(12, "egg, onion, tomato, bread"),
    *cooked(12, "egg, onion, tomato, shrimp, bread"),
    *cooked(40, "ground beef, egg, barbecue sauce, onion, corn, buns"),  # meatloaf
    *cooked(40, "egg, ricotta, canned tomatoes, garlic, basil, spinach, pasta"),  # lasagna
    *cooked(12, "chicken thigh, onion, garlic, cinnamon, carrot, rice"),  # in no style
]
HOME = ["tofu", "soy sauce", "garlic", "ginger", "broccoli", "cabbage", "corn", "rice", "egg noodles"]


@pytest.fixture(scope="module")
def cook() -> Cook:
    return learn(MEALS, {food: Nutrition(protein=10, calories=200) for food in load_foods().usda})


def test_a_style_needs_most_of_its_needs() -> None:
    meal = cooked(1, "tofu, soy sauce, garlic, ginger")[0]
    assert is_in_style(meal, STYLES["soy-garlic"])
    assert is_in_style(cooked(1, "tofu, pesto")[0], STYLES["pesto"])  # its one need is enough
    assert not is_in_style(cooked(1, "tofu, soy sauce, garlic")[0], STYLES["soy-garlic"])
    assert not is_in_style(cooked(1, "tofu, honey, garlic")[0], STYLES["honey-mustard"])


def test_what_a_meal_is_about(cook: Cook) -> None:
    def about(items: str) -> str | None:
        return main_protein(frozenset(items.split(", ")), cook.foods, cook.roles, cook.table)

    assert about("tofu, egg, rice") == "tofu"
    assert about("egg, onion") == "egg"
    assert about("lentils, onion") == "lentils"
    assert about("shrimp, tofu") is None
    assert about("egg, lentils") is None
    assert about("egg, breadcrumbs, eggplant") is None  # the egg only holds it together
    assert about("rice, onion") is None


def test_only_what_people_cook_is_allowed(cook: Cook) -> None:
    assert cook.backing["tofu", "soy-garlic"].meals == 27
    assert ("shrimp", "barbecue") not in cook.backing
    assert ("egg", "barbecue") not in cook.backing
    assert ("egg", "tomato-basil") not in cook.backing
    assert ("egg", "scramble") in cook.backing


def test_a_rare_food_borrows_from_its_family(cook: Cook) -> None:
    assert cook.backing["salmon", "soy-garlic"].meals == cook.backing["white fish", "soy-garlic"].meals == 18


def test_minutes_are_the_middle_and_leave_out_the_slow_cooker(cook: Cook) -> None:
    assert cook.backing["tofu", "soy-garlic"].minutes == 35


def test_an_idea_uses_only_what_is_home(cook: Cook) -> None:
    (idea,) = cook.ideas(HOME)
    assert idea.title in ("Soy-garlic tofu with broccoli, over rice", "Soy-garlic tofu with cabbage, over egg noodles")
    assert set(idea.vegetables) == {"broccoli", "cabbage", "corn"}
    assert not idea.missing
    assert idea.fit > 0
    assert {idea.protein.item, idea.base.item, *idea.uses, *idea.vegetables} <= set(HOME) | cook.assumed
    assert set(idea.nice) <= set(HOME) | cook.assumed
    assert idea.grams == pytest.approx((250 + 75) / 10)  # at 10 g in 100 g


def test_no_protein_base_or_vegetable_means_no_idea(cook: Cook) -> None:
    for gone in (["tofu"], ["rice", "egg noodles"], ["broccoli", "cabbage", "corn"]):
        assert cook.ideas([item for item in HOME if item not in gone], may_miss=1) == []


def test_a_missing_thing_is_named(cook: Cook) -> None:
    home = [item for item in HOME if item != "ginger"]
    assert cook.ideas(home) == []
    (idea,) = cook.ideas(home, may_miss=1)
    assert idea.missing == ("ginger",)
    assert "(needs ginger)" in "\n".join(lines([idea]))


def test_an_avoided_food_is_never_named_even_to_buy(cook: Cook) -> None:
    kitchen = [*HOME, "egg", "shrimp", "onion", "tomato", "bread", "pasta", "lemon", "peas", "salmon", "cucumber"]
    everything = cook.ideas(kitchen, may_miss=1)
    named = {item for idea in everything for item in (idea.protein.item, idea.base.item, *idea.uses, *idea.vegetables, *idea.nice)}
    assert len(everything) >= 4
    for item in named:
        never = covered_by(item, default_matcher())
        for idea in cook.ideas(kitchen, never, may_miss=1):
            text = " ".join(lines([idea]))
            assert f" {plain(item)} " not in f" {plain(text)} "


def test_avoiding_a_word_covers_every_food_with_it() -> None:
    matcher = default_matcher()
    assert {"ground beef", "beef steak", "beef broth", "beef chuck"} <= covered_by("beef", matcher)
    assert covered_by("eggs", matcher) >= {"egg", "egg noodles"}
    assert "eggplant" not in covered_by("eggs", matcher)
    assert covered_by("shrimps", matcher) >= {"shrimp", "shrimp paste"}
    assert not covered_by("moon dust", matcher)


def test_the_words_follow_what_fills_each_need(cook: Cook) -> None:
    idea = next(idea for idea in cook.ideas(["shrimp", "lemon", "garlic", "peas", "pasta"], avoid=["butter"]))
    assert "with olive oil in the same pan" in idea.how
    assert idea.how.endswith("Shrimp takes 2 to 3 minutes, until it's pink and curled.")


def test_eggs_alone_and_eggs_with_something(cook: Cook) -> None:
    both = {idea.protein.item: idea for idea in cook.ideas(["egg", "shrimp", "onion", "tomato", "bread"])}
    assert both["egg"].title == "Scrambled eggs with tomato, on bread"
    assert "shrimp" not in both["egg"].how
    assert both["egg"].grams == pytest.approx(26)
    assert both["shrimp"].title == "Scrambled eggs with shrimp and tomato, on bread"
    assert both["shrimp"].grams == pytest.approx(36)  # the two eggs count too
    assert "200 g shrimp, 2 eggs (100 g), 2 slices of bread (60 g)" in "\n".join(lines([both["shrimp"]]))


def test_calories_count_the_oil_and_the_rest(cook: Cook) -> None:
    (tofu,) = cook.ideas(HOME)
    assert tofu.calories == pytest.approx(2 * (250 + 75 + 14) + 50)
    assert "Roughly 750 calories, counting 1 tbsp of oil" in "\n".join(lines([tofu]))
    (shrimp,) = cook.ideas(["shrimp", "lemon", "garlic", "peas", "pasta"])
    assert [extra.item for extra in shrimp.extras] == ["butter"]  # its own fat, so no oil on top
    both = {idea.protein.item: idea for idea in cook.ideas(["egg", "shrimp", "onion", "tomato", "bread"])}
    assert both["shrimp"].calories - both["egg"].calories == pytest.approx(2 * (200 + 100 - 200))


def test_the_list_mixes_proteins_and_styles(cook: Cook) -> None:
    kitchen = [*HOME, "salmon", "white fish", "cucumber", "shrimp", "lemon", "peas", "pasta", "egg", "onion", "tomato", "bread"]
    ideas = cook.ideas(kitchen)
    assert len({idea.style.name for idea in ideas[:3]}) == 3
    by_points = sorted(ideas, key=lambda idea: -idea.points)
    assert in_order(reversed(ideas)) == ideas  # the order it's given in doesn't matter
    assert ideas[0] == by_points[0]


def test_slow_ideas_step_back_a_little(cook: Cook) -> None:
    ideas = {idea.protein.item: idea for idea in cook.ideas(["shrimp", "lemon", "garlic", "peas", "pasta", *HOME])}
    assert ideas["shrimp"].points == pytest.approx(ideas["shrimp"].fit + 0.005 * (ideas["shrimp"].grams - 25))
    assert ideas["tofu"].points == pytest.approx(ideas["tofu"].fit + 0.005 * (ideas["tofu"].grams - 25) - 0.003 * 5)


def test_counting_what_a_kitchen_gives(cook: Cook) -> None:
    kitchen = [*HOME, "shrimp", "lemon", "peas", "pasta"]
    first, everything, week, half, *without = report(cook, kitchen)
    assert first.startswith(f"{len(cook.backing)} of 198 ")
    assert everything.startswith("All 13 at home: 2 ideas")
    assert week.startswith("7 basics, 2 proteins and 3 vegetables: 2 in the middle")
    assert half.startswith("Any 6: ")
    assert without[0] == "Without garlic: 0 ideas"


def test_the_sample_pantry_is_forty_known_foods() -> None:
    names = read_pantry(SAMPLE_PANTRY)
    assert len(names) == len(items_of(names, default_matcher())) == 40


def test_the_commands(downloads: Path, tmp_path: Path, capsys: pytest.CaptureFixture[str]) -> None:
    pantry = tmp_path / "pantry.txt"
    pantry.write_text("# mine\nrice\nmoon dust  # from a friend\nturkey\n", encoding="utf-8")
    assert main(["ideas", "tofu", "--pantry", str(pantry), "--avoid", "turkey", "beef", "--data", str(downloads)]) == 0
    out = capsys.readouterr().out
    assert "left out: moon dust" in out
    assert "beef broth" in out
    assert "0 ideas from 3 foods" in out
    with pytest.raises(SystemExit):
        main(["ideas", "--data", str(downloads)])
    assert "say what's at home" in capsys.readouterr().err
    with pytest.raises(SystemExit):
        main(["ideas", "tofu", "--avoid", "moon dust", "--data", str(downloads)])
    assert "can't tell what to avoid for: moon dust" in capsys.readouterr().err
