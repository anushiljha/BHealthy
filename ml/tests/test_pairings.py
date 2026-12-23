"""Tests for counting pairs, and for how well two foods go together."""

from dataclasses import replace
from itertools import combinations
from pathlib import Path

import numpy as np
import pytest

from meals.__main__ import main
from meals.items import load_items
from meals.pairings import count, load_roles
from meals.sources import Meal


def meals(*lists: str) -> list[Meal]:
    return [Meal("food_com", frozenset(one.split(", "))) for one in lists]


SOME = meals(
    "tofu, soy sauce", "tofu, soy sauce", "tofu, soy sauce, rice", "tofu, rice", "corn, salsa", "corn, salsa", "corn, rice", "corn, tofu"
)


def test_counts() -> None:
    known = count(SOME)
    tofu, soy, corn = (known.place[item] for item in ("tofu", "soy sauce", "corn"))
    assert known.meals == 8
    assert known.seen[tofu] == 5
    assert known.together[tofu, soy] == known.together[soy, tofu] == 3
    assert known.together[soy, corn] == 0


def test_fit_is_above_zero_for_friends_and_below_for_strangers() -> None:
    known = count(SOME)
    fit = known.fit()
    tofu, soy, corn, okra = (known.place[item] for item in ("tofu", "soy sauce", "corn", "okra"))
    assert fit[tofu, soy] == pytest.approx(np.log((3 + 2) / (5 * 3 / 8 + 2)))
    assert fit[soy, corn] < 0
    assert fit[tofu, tofu] == 0
    assert fit[tofu, okra] == 0  # never seen, so nothing is known
    assert np.array_equal(fit, fit.T)


def test_two_very_common_items_do_not_overflow() -> None:
    known = count(meals("onion, salt"))
    often = replace(known, meals=100_000, together=known.together * 60_000)
    onion, salt = known.place["onion"], known.place["salt"]
    assert often.fit()[onion, salt] == pytest.approx(np.log(60_000 / 36_000), abs=0.001)


def test_without_rare_pairs() -> None:
    known = count(SOME)
    phone = known.without_rare(3)
    tofu, soy, rice = (known.place[item] for item in ("tofu", "soy sauce", "rice"))
    assert phone.together[tofu, soy] == 3
    assert phone.together[tofu, rice] == 0
    assert phone.fit()[tofu, rice] < 0  # a rare pair counts against, it isn't unknown
    assert known.together[tofu, rice] == 2


def test_partners_come_best_first() -> None:
    found = count(SOME).partners(["tofu"], ["corn", "soy sauce", "rice", "okra", "tofu"])
    assert [item for item, _ in found] == ["soy sauce", "rice", "corn"]
    assert found[0][1] > 1 > found[-1][1]


def test_every_role_has_its_own_items() -> None:
    roles, table = load_roles(), load_items()
    assert list(roles) == ["protein", "vegetable", "base", "flavor"]
    for one, other in combinations(roles, 2):
        assert not set(roles[one]) & set(roles[other])
    assert not any(table.shelf[item] == "staple" for items in roles.values() for item in items)


def test_a_role_with_an_unknown_item_is_refused(tmp_path: Path) -> None:
    path = tmp_path / "roles.toml"
    path.write_text('[base]\nalso = ["rice", "moon dust"]\n', encoding="utf-8")
    with pytest.raises(ValueError, match="base: not in the pantry table: moon dust"):
        load_roles(path=path)


def test_goes_with(downloads: Path, capsys: pytest.CaptureFixture[str]) -> None:
    assert main(["goes-with", "chicken thighs", "--data", str(downloads)]) == 0
    first, vegetable, *_ = capsys.readouterr().out.splitlines()
    assert first.startswith("With chicken thigh, ")
    assert vegetable.startswith("  vegetable: bok choy 1.")


def test_goes_with_needs_known_foods_and_the_downloads(tmp_path: Path, capsys: pytest.CaptureFixture[str]) -> None:
    with pytest.raises(SystemExit):
        main(["goes-with", "chicken thighs", "moon dust", "--data", str(tmp_path)])
    assert "not in the pantry table: moon dust" in capsys.readouterr().err
    with pytest.raises(SystemExit):
        main(["goes-with", "chicken thighs", "--data", str(tmp_path)])
    assert "food-com-2019.zip is missing" in capsys.readouterr().err
