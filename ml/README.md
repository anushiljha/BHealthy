# Meal data

The data behind the app's meal ideas: which foods there are, what goes with what,
and how much protein it comes to. Everything runs on a computer and ends in one
small file for the phone. What it does and why is in
[the food data spec](../docs/specs/food-data.md).

It goes from the pantry items, and the matcher that turns an ingredient's name into one
of them, to the pairings, which say what goes with what, to the ideas themselves and the
file. Nothing in the app reads that file yet.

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

## Trying the pairings

These need the downloads. `meals/sources.toml` says where each one is and
what to name it. Put them in `data/`, which git ignores, or name another folder with
`--data`.

```
python -m meals goes-with "chicken thighs" "soy sauce"
python -m meals check-pairings
```

The first lists what people cook with those foods, and what they rarely do. The second
quizzes the pairings on meals they've never seen, next to simpler and fancier ways of
choosing. Each takes about 20 seconds.

## Trying the ideas

```
python -m meals ideas tofu eggs rice broccoli onions garlic "soy sauce"
python -m meals ideas --pantry sample/pantry.txt --avoid tuna --show 20
python -m meals check-ideas
```

The first two say what to eat with what's at home, and what one more thing would add.
Herbs, spices, oil, butter and such are assumed. A food to avoid covers everything with
that word in its name, so "beef" is beef broth too, and the list is printed so you can
see what it missed: "fish" doesn't cover salmon. The last counts the ideas that a full
kitchen, a normal week and half a kitchen give.

Each idea has a rough number of calories and says what it counted besides the amounts
above it, such as a spoon of oil. It's for those amounts: half the rice is another
number.

No downloads? `--sample` instead of `--data` counts the forty recipes in `sample/`. They're
enough to see it work, and too few to say what goes with what.

## Building the phone's file

```
python -m meals build
python -m meals check-file build/food.sqlite
python -m meals ideas --pantry sample/pantry.txt --file build/food.sqlite
```

The first makes the file from the downloads in about 20 seconds, checks it, and only then
puts it in `build/`, which git ignores. The last makes the ideas from the file, the way the
phone will, and takes half a second.

## What's here

| File | Holds |
| --- | --- |
| `meals/items.toml` | The pantry items, by shelf, with the other names each goes by |
| `meals/words.toml` | Words that never matter, words that always do, brands and spellings |
| `meals/names.py` | Writing every name one way |
| `meals/items.py` | Reading the table, and refusing one where a name means two items |
| `meals/matcher.py` | From a name to an item, or to nothing when it isn't sure |
| `meals/labels.py` | Scoring the matcher on the labeled names |
| `meals/sources.toml` | The downloads: where from, their checksums, and which recipes are meals |
| `meals/sources.py` | From the downloads to meals, each just a set of pantry items |
| `meals/roles.toml` | Which foods can be a meal's protein, vegetable, base or flavor |
| `meals/pairings.py` | Counting pairs, and how well two foods go together |
| `meals/quiz.py` | Testing the pairings on meals kept aside |
| `meals/styles.toml` | The 18 styles: what each needs, its swaps, its bases and how to cook it |
| `meals/foods.toml` | A serving of each protein, base and rich extra, and the USDA food behind its numbers |
| `meals/styles.py` | Reading those two, and refusing a style that names something it can't have |
| `meals/ideas.py` | From a pantry to ideas, and the order they come in |
| `meals/weeks.py` | How many ideas a kitchen gives |
| `meals/food.sql` | The tables of the phone's file, and the rules it keeps itself |
| `meals/phone.py` | Writing that file, checking one and reading it back |
| `labels/` | The labeled names, and how they were drawn |
| `sample/` | A made-up kitchen, forty recipes written for this repo, and USDA's numbers for each serving |

## Adding a food

Add a line to its shelf in `items.toml`, with other names only where the matcher
doesn't get there by itself. Then run the tests: they fail if a name now means two
things or if the scores drop.

## Adding a style or a protein

Add a card to `styles.toml` or `foods.toml`; the notes at the top of each say what goes
in it. A protein's `usda` is the exact name in USDA's SR Legacy, and `sample/usda.csv` needs
its numbers too. The tests check that a
style names no food in its how-to that it could be made without. Then look at what
`ideas` makes of it: a protein and a style need ten real meals between them.

## What isn't here

The downloaded recipes, anything counted from them, and the file built for the phone. They
aren't ours to share.
