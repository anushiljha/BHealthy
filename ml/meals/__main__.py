"""Commands for the meal data.

    python -m meals match "diced red onions" "almond milk"
    python -m meals check-names [practice|test] [--show]
    python -m meals goes-with "chicken thighs" "soy sauce" [--data FOLDER]
    python -m meals check-pairings [--data FOLDER]
    python -m meals ideas [tofu rice ...] [--pantry FILE] [--avoid FOOD ...] [--data FOLDER | --sample | --file FILE]
    python -m meals check-ideas [--data FOLDER]
    python -m meals build [--data FOLDER | --sample] [--to FILE]
    python -m meals check-file FILE
"""

from __future__ import annotations

import argparse
import hashlib
from collections.abc import Iterator, Sequence
from pathlib import Path

from .ideas import Cook, covered_by, lines, load_cook, read_pantry
from .labels import FOLDER, grade_all, read_labels, report
from .matcher import Matcher, default_matcher
from .names import HERE
from .pairings import Pairings, count, load_roles
from .phone import FoodFileError, read, write
from .quiz import ASKED
from .quiz import report as quiz_report
from .sources import SAMPLE, DownloadError, items_of, read_meals
from .weeks import report as weeks_report

SAMPLE_PANTRY = SAMPLE / "pantry.txt"
BUILT = HERE.parent / "build"  # which git ignores
ALMOST = 5  # how many ideas with something missing are worth listing


def partners_report(pairings: Pairings, foods: list[str]) -> Iterator[str]:
    yield f"With {' and '.join(foods)}, and how many times as often as by chance:"
    roles = load_roles()
    for role in ASKED:
        found = [f"{item} {times:.1f}" for item, times in pairings.partners(foods, roles[role])]
        yield f"  {role}: {', '.join(found[:8])}"
        yield f"    rarely: {', '.join(found[:7:-1][:4])}"


def ideas_report(cook: Cook, matcher: Matcher, names: list[str], avoid: list[str], show: int) -> Iterator[str]:
    have = items_of(names, matcher)
    never = frozenset(item for name in avoid for item in covered_by(name, matcher))
    if unknown := [name for name in names if not matcher.match(name).items]:
        yield f"Not in the pantry table, so left out: {', '.join(unknown)}"
    if no_card := sorted(have.intersection(cook.roles["protein"]) - set(cook.foods.proteins) - never):
        yield f"No ideas are written yet for: {', '.join(no_card)}"
    if never:
        yield f"Never: {', '.join(sorted(never))}"
    found = cook.ideas(have, never)
    yield f"{len(found)} ideas from {len(have)} foods\n"
    yield from lines(found[:show])
    if almost := [idea for idea in cook.ideas(have, never, may_miss=1) if idea.missing]:
        yield f"{len(almost)} more with one more thing, such as:\n"
        yield from lines(almost[:ALMOST])


def file_report(path: Path, cook: Cook) -> Iterator[str]:
    pairs = int((cook.known.together > 0).sum() - (cook.known.seen > 0).sum()) // 2
    data = path.read_bytes()
    yield f"{path} is good: {len(data) / 1000:,.0f} kB"
    yield f"  {len(cook.table.shelf)} items by {len(cook.table.names):,} names, and {pairs:,} pairs from {cook.known.meals:,} meals"
    yield f"  {len(cook.styles)} styles and {len(cook.foods.proteins)} proteins, {len(cook.backing)} of them together"
    yield f"  sha256 {hashlib.sha256(data).hexdigest()}"


def main(arguments: Sequence[str] | None = None) -> int:
    parser = argparse.ArgumentParser(prog="python -m meals", description="Commands for the meal data.")
    commands = parser.add_subparsers(dest="command", required=True)
    match = commands.add_parser("match", help="say which pantry item each name is")
    match.add_argument("names", nargs="+", metavar="NAME")
    check = commands.add_parser("check-names", help="score the matcher on names labeled by hand")
    check.add_argument("labels", nargs="?", choices=("practice", "test"), default="practice")
    check.add_argument("--show", action="store_true", help="list every name it got wrong")
    downloads = argparse.ArgumentParser(add_help=False)
    data = {"type": Path, "default": HERE.parent / "data", "metavar": "FOLDER", "help": "where the downloads are"}
    downloads.add_argument("--data", **data)
    sample = {"action": "store_const", "const": None, "dest": "data", "help": "use the few recipes in sample/ instead"}
    pair = commands.add_parser("goes-with", parents=[downloads], help="say what people cook with these foods")
    pair.add_argument("foods", nargs="+", metavar="FOOD")
    commands.add_parser("check-pairings", parents=[downloads], help="quiz the pairings on meals kept aside")
    idea = commands.add_parser("ideas", help="say what to eat with what's at home")
    idea.add_argument("foods", nargs="*", metavar="FOOD", help="what's at home; herbs, spices, oil and such are assumed")
    idea.add_argument("--pantry", type=Path, metavar="FILE", help="a list of what's at home, one food a line")
    idea.add_argument("--avoid", nargs="+", default=[], metavar="FOOD", help="foods to never suggest")
    idea.add_argument("--show", type=int, default=10, metavar="N", help="how many ideas to print")
    built = idea.add_mutually_exclusive_group()
    built.add_argument("--data", **data)
    built.add_argument("--sample", **sample)
    built.add_argument("--file", type=Path, metavar="FILE", help="read a built file, which is far quicker")
    build = commands.add_parser("build", help="make the phone's file")
    counted = build.add_mutually_exclusive_group()
    counted.add_argument("--data", **data)
    counted.add_argument("--sample", **sample)
    build.add_argument("--to", type=Path, metavar="FILE", help="where to put it, instead of the build folder")
    whole = commands.add_parser("check-file", help="say whether a built file is one the phone can use")
    whole.add_argument("file", type=Path, metavar="FILE")
    commands.add_parser("check-ideas", parents=[downloads], help="count the ideas a full kitchen and a normal week give")
    options = parser.parse_args(arguments)
    try:
        return _run(options, parser)
    except (DownloadError, FoodFileError) as problem:
        parser.error(str(problem))


def _run(options: argparse.Namespace, parser: argparse.ArgumentParser) -> int:
    matcher = default_matcher()
    if options.command == "match":
        for name in options.names:
            found = matcher.match(name)
            print(f"{name}: {' + '.join(found.items) or 'not in the pantry table'} ({found.how})")
    elif options.command == "goes-with":
        foods = sorted(items_of(options.foods, matcher))
        if unknown := [food for food in options.foods if not matcher.match(food).items]:
            parser.error(f"not in the pantry table: {', '.join(unknown)}")
        for line in partners_report(count(read_meals(options.data)), foods):
            print(line)
    elif options.command == "check-pairings":
        for line in quiz_report(read_meals(options.data)):
            print(line)
    elif options.command == "ideas":
        names = [*options.foods, *(read_pantry(options.pantry) if options.pantry else [])]
        if not names:
            parser.error("say what's at home, or name a file with --pantry")
        if unknown := [name for name in options.avoid if not covered_by(name, matcher)]:
            parser.error(f"can't tell what to avoid for: {', '.join(unknown)}")
        cook = read(options.file) if options.file else load_cook(options.data)
        for line in ideas_report(cook, matcher, names, options.avoid, options.show):
            print(line)
    elif options.command == "build":
        path = options.to or BUILT / ("food.sqlite" if options.data else "sample-food.sqlite")
        write(load_cook(options.data), path)
        for line in file_report(path, read(path)):
            print(line)
    elif options.command == "check-file":
        for line in file_report(options.file, read(options.file)):
            print(line)
    elif options.command == "check-ideas":
        pantry = sorted(items_of(read_pantry(SAMPLE_PANTRY), matcher))
        for line in weeks_report(load_cook(options.data), pantry):
            print(line)
    else:
        for line in report(grade_all(read_labels(FOLDER / f"{options.labels}.csv"), matcher), show=options.show):
            print(line)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
