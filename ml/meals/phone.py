"""The file the phone gets: written from the counts, checked, and read back.

A file holds everything `Cook` needs, so the ideas made from it here are the ones the phone
should make. Nothing in it is a recipe, and nothing in it is about you.
"""

from __future__ import annotations

import sqlite3
from collections import defaultdict
from collections.abc import Iterator
from contextlib import closing
from pathlib import Path

import numpy as np

from .ideas import Backing, Cook, lines
from .items import ItemTable
from .names import HERE
from .pairings import Pairings
from .sources import Nutrition
from .styles import Foods, Serving, Style, blanks

SCHEMA = (HERE / "food.sql").read_text(encoding="utf-8")
FORMAT = 1  # goes up when food.sql changes in a way the app has to know about
FOOD_FILE = 0x42484644  # "BHFD", so it's never mistaken for anything else
APP_COPY = 0x42484C59  # "BHLY", which the app's own database and its copies carry

KINDS = {"protein": "proteins", "base": "bases", "extra": "extras"}

# What the schema can't say. Each of these finds what's wrong, so a good file gives no rows.
RULES = {
    "holds no pairs": "SELECT '' WHERE NOT EXISTS (SELECT 1 FROM pair)",
    "holds no proteins that suit a style": "SELECT '' WHERE NOT EXISTS (SELECT 1 FROM style_protein)",
    "doesn't say how many meals were counted": "SELECT '' WHERE NOT EXISTS (SELECT 1 FROM about)",
    "has an item in more meals than were counted": "SELECT name FROM item WHERE meals > (SELECT meals FROM about)",
    "has a pair seen more often than one of the two": """
        SELECT a.name || ' + ' || b.name FROM pair JOIN item a ON a.id = first JOIN item b ON b.id = second
        WHERE pair.meals > min(a.meals, b.meals)""",
    "has an item that doesn't go by its own name": "SELECT name FROM item WHERE id NOT IN (SELECT item FROM item_name)",
    "has a serving of something that isn't a protein or a base": """
        SELECT item.name FROM serving JOIN item ON item.id = item WHERE kind <> 'extra' AND role IS NOT kind""",
    "has a base with no place in a title": """
        SELECT item.name FROM serving JOIN item ON item.id = item WHERE kind = 'base' AND phrase = ''""",
    "has a style that needs nothing": "SELECT name FROM style WHERE id NOT IN (SELECT style FROM style_need)",
    "has a style with no base": "SELECT name FROM style WHERE id NOT IN (SELECT style FROM style_base)",
    "has a style with a base there's no serving of": """
        SELECT style.name || ' + ' || item.name FROM style_base JOIN style ON style.id = style JOIN item ON item.id = item
        WHERE item NOT IN (SELECT item FROM serving WHERE kind = 'base')""",
    "has a style with a protein there's no serving of": """
        SELECT style.name || ' + ' || item.name
        FROM (SELECT style, item FROM style_adds UNION SELECT style, item FROM style_protein)
        JOIN style ON style.id = style JOIN item ON item.id = item
        WHERE item NOT IN (SELECT item FROM serving WHERE kind = 'protein')""",
    "has a style that adds a protein without words for it alone, or the other way around": """
        SELECT name FROM style WHERE (how_alone <> '') <> (id IN (SELECT style FROM style_adds))""",
    "counts a spoon of oil and doesn't say what's in one": """
        SELECT '' WHERE EXISTS (SELECT 1 FROM style WHERE oil) AND NOT EXISTS (
            SELECT 1 FROM serving JOIN item ON item.id = item WHERE kind = 'extra' AND item.name = 'vegetable oil')""",
}


class FoodFileError(Exception):
    """The file isn't one the phone should use."""


def write(cook: Cook, path: Path) -> None:
    """Build the file beside `path`, check it, and only then put it there."""
    path.parent.mkdir(parents=True, exist_ok=True)
    new = path.with_name(f"{path.name}.new")
    new.unlink(missing_ok=True)
    try:
        with closing(sqlite3.connect(new)) as db:
            db.executescript(f"PRAGMA application_id = {FOOD_FILE}; PRAGMA user_version = {FORMAT}; BEGIN; {SCHEMA} COMMIT;")
            with db:
                _fill(db, cook)
        read(new)
        new.replace(path)
    finally:
        new.unlink(missing_ok=True)


def _fill(db: sqlite3.Connection, cook: Cook) -> None:
    def add(table: str, rows: list[tuple]) -> None:
        if rows:
            db.executemany(f"INSERT INTO {table} VALUES ({', '.join('?' * len(rows[0]))})", rows)

    known = cook.known
    number = {item: place + 1 for place, item in enumerate(known.items)}
    role = {item: name for name, items in cook.roles.items() for item in items}
    add("about", [(1, known.meals)])
    seen = known.seen.tolist()
    add("item", [(i, item, cook.table.shelf[item], role.get(item), item in cook.assumed, seen[i - 1]) for item, i in number.items()])
    add("item_name", sorted((name, number[item]) for name, item in cook.table.names.items()))
    firsts, seconds = np.nonzero(np.triu(known.together, 1))
    counts = known.together[firsts, seconds]
    add("pair", list(zip((firsts + 1).tolist(), (seconds + 1).tolist(), counts.tolist(), strict=True)))
    for kind, foods in KINDS.items():
        for item, food in sorted(getattr(cook.foods, foods).items()):
            inside = cook.nutrition[food.usda]
            words = (food.name, food.phrase, food.amount, food.before, food.after, food.usda)
            add("serving", [(kind, number[item], food.grams, food.each, *words, inside.protein, inside.calories)])
    for i, style in enumerate(cook.styles, 1):
        add("style", [(i, style.name, style.title, style.how, style.oil, style.alone_title, style.alone_how)])
        needs = [(i, need, swap, number[item]) for need, swaps in enumerate(style.needs, 1) for swap, item in enumerate(swaps, 1)]
        add("style_need", needs)
        add("style_nice", [(i, place, number[item]) for place, item in enumerate(style.nice, 1)])
        add("style_base", [(i, place, number[item]) for place, item in enumerate(style.bases, 1)])
        add("style_adds", sorted((i, number[item], grams) for item, grams in style.adds.items()))
        suits = [(i, number[item], b.meals, b.minutes) for (item, name), b in cook.backing.items() if name == style.name]
        add("style_protein", sorted(suits))


def read(path: Path) -> Cook:
    """What's in a file, once it has passed every check."""
    if not path.is_file():
        raise FoodFileError(f"{path} is missing")
    data = path.read_bytes()
    if not data.startswith(b"SQLite format 3\0"):
        raise FoodFileError(f"{path.name} isn't a food file")
    # Its header says how long it is. SQLite opens a shorter one all the same, with zeros for the rest.
    if len(data) != int.from_bytes(data[16:18]) * int.from_bytes(data[28:32]):
        raise FoodFileError(f"{path.name} is damaged: part of it is missing")
    try:
        # In memory, because SQLite skips the tables' rules when it checks a file opened to read only.
        with closing(sqlite3.connect(":memory:")) as db:
            db.deserialize(data)
            if problem := next(_problems(db), None):
                raise FoodFileError(f"{path.name} {problem}")
            cook = _read(db)
    except (sqlite3.DatabaseError, UnicodeDecodeError) as problem:
        raise FoodFileError(f"{path.name} is damaged: {problem}") from None
    if problem := _wordless(cook):
        raise FoodFileError(f"{path.name} {problem}")
    return cook


def _problems(db: sqlite3.Connection) -> Iterator[str]:
    """What's wrong with a file, the first thing first: each check relies on those before it."""

    def value(pragma: str) -> int | str:
        return db.execute(f"PRAGMA {pragma}").fetchone()[0]

    db.execute("PRAGMA trusted_schema = OFF")
    if (made_as := value("application_id")) != FOOD_FILE:
        yield "is a copy of the app's own log, not a food file" if made_as == APP_COPY else "isn't a food file"
    if (made_in := value("user_version")) != FORMAT:
        yield f"is in format {made_in}, and only format {FORMAT} can be read"
    with closing(sqlite3.connect(":memory:")) as fresh:
        fresh.executescript(SCHEMA)
        everything = "SELECT type, name, sql FROM sqlite_schema ORDER BY name"
        if db.execute(everything).fetchall() != fresh.execute(everything).fetchall():
            yield f"doesn't have the tables of format {FORMAT}"
    if (damage := value("integrity_check")) != "ok":  # also looks for rows that break the schema's rules
        yield f"is damaged: {damage}"
    if loose := db.execute("PRAGMA foreign_key_check").fetchone():
        yield f"is damaged: {loose[0]} names a row of {loose[2]} that isn't there"
    for problem, rule in RULES.items():
        if found := [name for (name,) in db.execute(rule)]:
            yield problem + (f": {', '.join(found[:3])}" if found[0] else "")


def _read(db: sqlite3.Connection) -> Cook:
    rows = db.execute("SELECT id, name, shelf, role, assumed, meals FROM item ORDER BY id").fetchall()
    items = {row[0]: row[1] for row in rows}
    names = {name: items[item] for name, item in db.execute("SELECT name, item FROM item_name")}
    words: dict[str, set[str]] = {item: set() for item in items.values()}
    for name, item in names.items():
        words[item].update(name.split())
    table = ItemTable({row[1]: row[2] for row in rows}, names, {item: frozenset(found) for item, found in words.items()})

    place = {item: i for i, item in enumerate(items)}
    together = np.diag(np.array([row[5] for row in rows], dtype=np.int32))
    for first, second, meals in db.execute("SELECT first, second, meals FROM pair"):
        together[place[first], place[second]] = together[place[second], place[first]] = meals
    (counted,) = db.execute("SELECT meals FROM about").fetchone()

    foods: dict[str, dict[str, Serving]] = {kind: {} for kind in KINDS}
    nutrition = {}
    for kind, item, grams, each, name, phrase, amount, before, after, usda, protein, calories in db.execute("SELECT * FROM serving"):
        foods[kind][items[item]] = Serving(items[item], grams, usda, name, phrase, amount, each, before, after)
        nutrition[usda] = Nutrition(protein, calories)

    needs: dict[int, dict[int, list[str]]] = defaultdict(lambda: defaultdict(list))
    for style, need, item in db.execute("SELECT style, need, item FROM style_need ORDER BY style, need, swap"):
        needs[style][need].append(items[item])

    def listed(table: str, style: int) -> tuple[str, ...]:
        return tuple(items[item] for (item,) in db.execute(f"SELECT item FROM {table} WHERE style = ? ORDER BY place", [style]))

    styles = {}
    for i, name, title, how, oil, title_alone, how_alone in db.execute("SELECT * FROM style ORDER BY id").fetchall():
        styles[i] = Style(
            name=name,
            needs=tuple(tuple(swaps) for swaps in needs[i].values()),
            nice=listed("style_nice", i),
            bases=listed("style_base", i),
            how=how,
            title=title,
            oil=bool(oil),
            adds={items[item]: grams for item, grams in db.execute("SELECT item, grams FROM style_adds WHERE style = ?", [i])},
            alone_how=how_alone,
            alone_title=title_alone,
        )
    backing = {
        (items[item], styles[style].name): Backing(meals, minutes)
        for style, item, meals, minutes in db.execute("SELECT style, item, meals, minutes FROM style_protein")
    }
    roles = {role: tuple(sorted(row[1] for row in rows if row[3] == role)) for role in ("protein", "vegetable", "base", "flavor")}
    return Cook(
        table=table,
        assumed=frozenset(row[1] for row in rows if row[4]),
        roles=roles,
        foods=Foods(**{KINDS[kind]: found for kind, found in foods.items()}, families={}, binds={}),
        nutrition=nutrition,
        styles=tuple(styles.values()),
        known=Pairings(tuple(items.values()), counted, together),
        backing=backing,
    )


def _wordless(cook: Cook) -> str | None:
    """What would go wrong only once an idea is on the screen."""
    for style in cook.styles:
        if odd := style.unfillable:
            return f"has nothing to fill {', '.join(sorted(odd))} with in {style.name}"
    for food in (*cook.foods.proteins.values(), *cook.foods.bases.values(), *cook.foods.extras.values()):
        if (odd := blanks(food.amount) - {"grams"}) or not (food.amount or food.each):
            return f"can't say how much {food.item} a serving is" + (f": {', '.join(sorted(odd))}" if odd else "")
    if not any(lines(cook.ideas(cook.table.shelf))):
        return "gives no ideas, even with everything at home"
    return None
