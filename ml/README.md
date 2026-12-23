# Meal data

The data behind the app's meal ideas: which foods there are, what goes with what,
and how much protein it comes to. Everything runs on a computer and ends in one
small file for the phone. What it does and why is in
[the food data spec](../docs/specs/food-data.md).

Built so far: the pantry items and the matcher that turns an ingredient's name into
one of them.

## Setting up

Python 3.12 or later, from this folder:

```
python -m venv .venv
.venv/bin/pip install -e ".[test]"       # .venv\Scripts\pip on Windows
.venv/bin/python -m pytest
```

## Trying the matcher

```
python -m meals match "diced red onions" "almond flour cake mix"
python -m meals check-names test --show
```

The first says which pantry item each name is. The second scores the matcher on
names labeled by hand and lists the ones it got wrong.

## What's here

| File | Holds |
| --- | --- |
| `meals/items.toml` | The pantry items, by shelf, with the other names each goes by |
| `meals/words.toml` | Words that never matter, words that always do, brands and spellings |
| `meals/names.py` | Writing every name one way |
| `meals/items.py` | Reading the table, and refusing one where a name means two items |
| `meals/matcher.py` | From a name to an item, or to nothing when it isn't sure |
| `meals/labels.py` | Scoring the matcher on the labeled names |
| `labels/` | The labeled names, and how they were drawn |

## Adding a food

Add a line to its shelf in `items.toml`, with other names only where the matcher
doesn't get there by itself. Then run the tests: they fail if a name now means two
things or if the scores drop.

## What isn't here

The recipes, anything counted from them, and the file built for the phone. They
aren't ours to share.
