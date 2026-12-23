"""Commands for the meal data.

    python -m meals match "diced red onions" "almond milk"
    python -m meals check-names [practice|test] [--show]
"""

from __future__ import annotations

import argparse
from collections.abc import Sequence

from .labels import FOLDER, grade_all, read_labels, report
from .matcher import default_matcher


def main(arguments: Sequence[str] | None = None) -> int:
    parser = argparse.ArgumentParser(prog="python -m meals", description="Commands for the meal data.")
    commands = parser.add_subparsers(dest="command", required=True)
    match = commands.add_parser("match", help="say which pantry item each name is")
    match.add_argument("names", nargs="+", metavar="NAME")
    check = commands.add_parser("check-names", help="score the matcher on names labeled by hand")
    check.add_argument("labels", nargs="?", choices=("practice", "test"), default="practice")
    check.add_argument("--show", action="store_true", help="list every name it got wrong")
    options = parser.parse_args(arguments)

    matcher = default_matcher()
    if options.command == "match":
        for name in options.names:
            found = matcher.match(name)
            print(f"{name}: {' + '.join(found.items) or 'not in the pantry table'} ({found.how})")
    else:
        for line in report(grade_all(read_labels(FOLDER / f"{options.labels}.csv"), matcher), show=options.show):
            print(line)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
