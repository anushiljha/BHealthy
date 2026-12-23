"""Tests for the quiz: fair questions, and a score that passes only when it should."""

import numpy as np
import pytest

from meals.items import load_items
from meals.pairings import count, load_roles
from meals.quiz import ASKED, ask, by_average, report, score, split, tenth, vectors
from meals.sources import Meal


def test_the_same_ingredients_always_land_in_the_same_part(two_kitchens: list[Meal]) -> None:
    learn, tune, test = split(two_kitchens)
    assert len(learn) + len(tune) + len(test) == len(two_kitchens)
    lists = [{meal.items for meal in part} for part in (learn, tune, test)]
    assert not (lists[0] & lists[1] or lists[0] & lists[2] or lists[1] & lists[2])
    assert tenth(Meal("indian", frozenset({"rice", "egg"}))) == tenth(Meal("food_com", frozenset({"egg", "rice"})))


def test_questions_are_fair(two_kitchens: list[Meal]) -> None:
    known, roles, shelf = count(two_kitchens), load_roles(), load_items().shelf
    questions = ask(two_kitchens[:200], known, seed=1)
    assert {q.role for q in questions} == set(ASKED)
    for q in questions:
        real, other, rest = known.items[q.real], known.items[q.other], {known.items[item] for item in q.rest}
        assert real in roles[q.role] and other in roles[q.role]
        assert real != other and not {real, other} & rest
        assert not any(shelf[item] == "staple" for item in rest)


def test_the_same_seed_asks_the_same(two_kitchens: list[Meal]) -> None:
    known = count(two_kitchens)

    def asked(seed: int) -> list[tuple[int, int]]:
        return [(q.real, q.other) for q in ask(two_kitchens, known, seed)]

    assert asked(1) == asked(1) != asked(2)


def test_meals_that_cannot_be_judged_are_left_out(two_kitchens: list[Meal]) -> None:
    known = count(two_kitchens)
    no_protein = Meal("food_com", frozenset({"rice", "corn", "cumin", "salsa"}))
    too_short = Meal("food_com", frozenset({"tofu", "rice", "soy sauce"}))
    assert ask([no_protein, too_short], known, seed=1) == []


def test_score_counts_a_tie_as_half(two_kitchens: list[Meal]) -> None:
    questions = ask(two_kitchens, count(two_kitchens), seed=1)
    assert score(questions, lambda item, rest: 0.0).right == 0.5
    answers = {id(q.rest): q.real for q in questions}
    assert score(questions, lambda item, rest: float(answers[id(rest)] == item)).right == 1
    assert str(score([], lambda item, rest: 0.0)) == "-"


def test_company_tells_two_kitchens_apart_and_popularity_does_not(two_kitchens: list[Meal]) -> None:
    learn, _, test = split(two_kitchens)
    known = count(learn)
    # Within a kitchen any food will do, so only the questions across them have an answer.
    across = [q for q in ask(test, known, seed=1) if not known.together[q.other, q.rest].all()]
    assert len(across) > 50
    assert score(across, by_average(known.fit())).right == 1
    assert score(across, by_average(vectors(known.fit(), 16))).right > 0.95
    assert score(across, lambda item, rest: float(known.seen[item])).right == pytest.approx(0.5, abs=0.15)


def test_judging_by_some_items_ignores_the_others() -> None:
    table = np.array([[0.0, 1.0, 5.0], [1.0, 0.0, 0.0], [5.0, 0.0, 0.0]])
    assert by_average(table)(0, np.array([1, 2])) == 3
    assert by_average(table, frozenset({1}))(0, np.array([1, 2])) == 1
    assert by_average(table, frozenset())(0, np.array([1, 2])) == 0


def test_report(two_kitchens: list[Meal]) -> None:
    lines = "\n".join(report(two_kitchens)).splitlines()
    assert lines[0].startswith("1,500 meals: ")
    assert any(line.startswith("    2.0 ") and line.endswith("<- used") for line in lines)
    assert sum(line.startswith("vegetable ") for line in lines) == 2
