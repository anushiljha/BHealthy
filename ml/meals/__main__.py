"""Commands for the meal data.

    python -m meals match "diced red onions" "almond milk"
    python -m meals check-names [practice|test] [--show]
    python -m meals goes-with "chicken thighs" "soy sauce" [--data FOLDER]
    python -m meals check-pairings [--data FOLDER]
"""

from __future__ import annotations

import argparse
from collections.abc import Iterator, Sequence
from pathlib import Path

from .labels import FOLDER, grade_all, read_labels, report
from .matcher import default_matcher
from .names import HERE
from .pairings import Pairings, count, load_roles
from .quiz import ASKED
from .quiz import report as quiz_report
from .sources import DownloadError, Meal, items_of, read_meals


def partners_report(pairings: Pairings, foods: list[str]) -> Iterator[str]:
    yield f"With {' and '.join(foods)}, and how many times as often as by chance:"
    roles = load_roles()
    for role in ASKED:
        found = [f"{item} {times:.1f}" for item, times in pairings.partners(foods, roles[role])]
        yield f"  {role}: {', '.join(found[:8])}"
        yield f"    rarely: {', '.join(found[:7:-1][:4])}"


def _meals(parser: argparse.ArgumentParser, folder: Path) -> list[Meal]:
    try:
        return read_meals(folder)
    except DownloadError as problem:
        parser.error(str(problem))


def main(arguments: Sequence[str] | None = None) -> int:
    parser = argparse.ArgumentParser(prog="python -m meals", description="Commands for the meal data.")
    commands = parser.add_subparsers(dest="command", required=True)
    match = commands.add_parser("match", help="say which pantry item each name is")
    match.add_argument("names", nargs="+", metavar="NAME")
    check = commands.add_parser("check-names", help="score the matcher on names labeled by hand")
    check.add_argument("labels", nargs="?", choices=("practice", "test"), default="practice")
    check.add_argument("--show", action="store_true", help="list every name it got wrong")
    downloads = argparse.ArgumentParser(add_help=False)
    downloads.add_argument("--data", type=Path, default=HERE.parent / "data", metavar="FOLDER", help="where the downloads are")
    pair = commands.add_parser("goes-with", parents=[downloads], help="say what people cook with these foods")
    pair.add_argument("foods", nargs="+", metavar="FOOD")
    commands.add_parser("check-pairings", parents=[downloads], help="quiz the pairings on meals kept aside")
    options = parser.parse_args(arguments)

    matcher = default_matcher()
    if options.command == "match":
        for name in options.names:
            found = matcher.match(name)
            print(f"{name}: {' + '.join(found.items) or 'not in the pantry table'} ({found.how})")
    elif options.command == "goes-with":
        foods = sorted(items_of(options.foods, matcher))
        if unknown := [food for food in options.foods if not matcher.match(food).items]:
            parser.error(f"not in the pantry table: {', '.join(unknown)}")
        for line in partners_report(count(_meals(parser, options.data)), foods):
            print(line)
    elif options.command == "check-pairings":
        for line in quiz_report(_meals(parser, options.data)):
            print(line)
    else:
        for line in report(grade_all(read_labels(FOLDER / f"{options.labels}.csv"), matcher), show=options.show):
            print(line)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
