# Food data

What to eat with what's at home, as short **meal ideas** instead of recipes. This
covers the data and the logic behind them: where the pairings come from, how an
ingredient line becomes a pantry item, how much protein a meal has, and which ideas
come first. The screens get their own spec, and nothing here ships before the gym
app is in daily use.

Every number below was measured on the real datasets in December 2026, with trial
code that isn't in the repo. The pipeline in [`ml/`](../../ml/README.md) is built
from this spec, and replaces the numbers here as each part of it is done. So far
that's everything but the protein estimate for recipes.

## What has to hold

1. An idea uses only what you have. If one thing is missing, the idea says which.
2. A food you never eat is never suggested.
3. Every protein number says which food it counts and how much of it. Calories are
   only rough, and say what else they counted.
4. No recipe text, and nothing built from the recipes, enters this repo.
5. One command rebuilds the phone's file from the raw downloads, and the same
   downloads always give the same file.
6. It all works offline. Nothing about your pantry, the foods you avoid or your
   choices leaves the phone, and none of it is written in this repo. Looking up a
   barcode will be the one exception, and sends only the number on the pack.

## A meal idea

> **Soy-garlic tofu with broccoli, over rice**
> or with cabbage, or bell pepper
> 250 g extra-firm tofu, 75 g dry rice · about 30 g protein · usually 35 min
> Roughly 650 calories, counting 1 tbsp of oil
> Press the tofu for ten minutes and cube it, so it crisps. Cook the tofu in a hot
> pan, then set aside. Vegetables next, then everything back in with the soy sauce,
> garlic and ginger.

An idea is a protein, a **style**, a base and a vegetable or two. There are no
measured spoons and no numbered steps.

- **Styles** are written by hand: 18 of them, such as masala, coconut curry,
  soy-garlic stir-fry, taco, lemon-garlic and fried rice. Each names what it needs
  (with swaps, such as lemon or lime), what's nice to have, the bases it goes with
  and how to cook it in one or two sentences. Those sentences name what you have: if
  it's lime, they say lime.
- **Proteins** carry a serving in grams and one line of their own: tofu gets
  pressed, shrimp takes 2 to 3 minutes, chicken is done at 165 °F (74 °C) inside.
  There are 11.
- **Vegetables** are picked from what you have. The best three are shown, and any of
  them will do.
- **Minutes** are the middle of what similar recipes state, up to 90. They run
  long, and your own time replaces them once you've cooked it.

### What goes with what

This is the part learned from data. Across 122,580 real meals, count how often two
ingredients turn up together, and compare that with how often they would by chance.
An idea's score is the average over all its pairs, with its first vegetable: the others
are offered in its place, not with it.

Tested once on 12,177 meals kept aside, with no ingredient list shared with the rest.
Take a real ingredient out, offer it next to another one drawn by how common it is,
and see which the score prefers:

| Picking the real | Tests | Popularity | Fit with the protein only | **Fit with everything** | Ingredient vectors |
| --- | --- | --- | --- | --- | --- |
| Vegetable | 4,748 | 56% | 69% | **82%** | 78% |
| Base | 3,250 | 51% | 73% | **86%** | 82% |
| Flavor | 7,642 | 52% | 74% | **87%** | 83% |

50% is a coin toss, and each figure is good to 1 or 2 points. Plain counting beat the
vectors, so there's no model to train or ship. The test shows that a pairing is one
people cook, not that you'll like it. Only your own choices can show that.

Only 3% of the meals are from the Indian set, so it was also scored alone. It isn't
drowned out: 94% of its flavors were picked right (146 tests, good to 4 points). It
has too few vegetables and bases in the test, 79 and 28, to say more than that they
do no worse.

### Which ideas are allowed

A protein and a style are paired only when at least 10 real meals do it, with that
food as the only main protein. Without that condition, eggs went with barbecue
sauce, because they hold meatloaf together. They do the same without meat: 63% of the
egg meals with tomato and basil had breadcrumbs, ricotta, flour or the like, so they
were lasagna and fritters. Next to one of those, an egg doesn't count.

A food with too few meals of its own borrows from its family: ground chicken from
chicken, salmon from other fish. Of 198 combinations of 11 proteins and 18 styles, 143
pass, backed by 15,509 meals. An idea that scores below zero, so less often together
than by chance, is dropped.

### Foods you never eat

The list is kept on the phone and starts empty. Ideas are built only from the item
table, so a food on the list can't get in, not even as the one thing to buy. A swap
steps in where there is one, and the idea goes where there isn't. "Beef" has to cover
every beef item in the table, since the matcher alone reads it as one cut. Recipes are
harder: with three foods
avoided, 1.6% of the recipes that passed the item check still named one of them, or
something as vague as "meat", in an ingredient the table didn't know. A second
check, on the words of the line and the title, is needed before any recipe is shown.

What's inside a packaged food isn't known, such as gelatin or the lard in some
refried beans. This is a list of preferences, **not protection from an allergy**.

## The pantry

You mark about 40 things as in or out. Staples (salt, pepper, water, oil, sugar,
flour), herbs, spices, butter, cornstarch and sesame oil are assumed. With
[one such list of 40](../../ml/sample/pantry.txt):

| At home | Ideas | Recipes you could follow exactly |
| --- | --- | --- |
| All 40 | 81 | 281 |
| A normal week: 23 basics, 2 proteins, 3 vegetables | 21 (16 to 26) | 42 (12 to 103) |
| Any 20 of the 40 | 6 (1 to 15) | 25 |

The second and third rows are the middle of 200 random draws; the brackets hold 8 in
10 of them. The recipes were counted in the trial, on 60 and 40 draws, among the 6,898
different Food.com meals that suit a weeknight and leave out the avoided foods. There
are fewer ideas than recipes, but they're steadier: 7% of those weeks had fewer than 5
recipes, and no week had fewer than 13 ideas. The basics matter most: without garlic,
the 81 ideas fall to 27. Half a kitchen can give none.

## Which ideas come first

A plain score, worked out on the phone from numbers you can see: how well it goes
together, what's missing, protein, time, and what you've cooked or turned down. The
list mixes proteins and styles, so it never opens with five stir-fries. An idea can
always say why it's there.

The weights are set by hand, in the units of the score above, where most ideas fall
between 0 and 0.8. An idea loses 0.45 for each one before it with the same protein, and
0.6 for each with the same style. Ten grams of protein past 25 add 0.05, and ten
minutes past 30 take off 0.03, so both only break near ties. Ideas with something
missing come after the rest. Cooked and turned-down meals come in on the phone, and
only they could tell whether these weights suit you.

**No trained ranker.** The plan was to learn one from the 1.13 million ratings. It
was tried on 1,306 people it had never seen, tuned on 650 others:

| Meals liked so far | Popularity | Popularity and taste | Gain | Likes picked out from equally popular meals |
| --- | --- | --- | --- | --- |
| 1 | 0.0241 | 0.0248 | +3%, borderline | 53% |
| 3 | 0.0243 | 0.0250 | +3%, borderline | 55% |
| 5 | 0.0245 | 0.0250 | +2%, not certain | 56% |
| 10 | 0.0253 | 0.0266 | +5%, not certain | 57% |

The middle columns are NDCG@10. In the last one, 50% is a coin toss.

- "People who liked this also liked" got a weight of zero in tuning every time.
- What signal there is comes from the ingredients, and grows slowly.
- Nothing told a person's likes from their own low ratings. Popularity came closest,
  at 52%.

People on a recipe site mostly rate what the site shows them, so popularity looks
strong there. The last column takes that away, and taste is still faint. A trained
model would add weight to the app for a gain nobody would notice.

## Protein and calories

**Ideas** use USDA values for a stated weight of the protein and the base, and leave
the vegetables out. The 81 ideas above run from 29 to 45 g a serving. Chickpeas are the
one protein that can fall short of 25 g: a can with rice comes to 23.

**Calories** are for the same amounts, and shown to the nearest 50. They count the
protein and the base, and what else in a style carries a lot: a tablespoon of oil for
anything cooked, unless the style has a fat of its own, and the coconut milk, peanut
butter, mayonnaise and so on, at about what ends up on one plate. The vegetables, onion,
tomato and thin sauces are 50 together. The 81 ideas come to between 450 and 950.

Checked outside the repo on 1,030 Food.com recipes that state their calories, at the
same amount of protein, because their servings are smaller. Over 39 kinds of meal, such
as soy-garlic chicken over rice, the estimate was typically 78 off, and within 200 for
34 of them. For a single recipe it's typically 20% off, and more often low than high,
since cheese and the other extras aren't counted. **One number for every meal would
have done as well there,** because with the protein held equal, cooks differ more than
dishes do. So the estimate is only worth showing if it follows the amounts: change the
rice, and it has to change too.

The pack's label wins when you type it in, because the same name can hide very
different foods. USDA's tofu runs from 7 to 17 g of protein per 100 g, and its raw
shrimp from 14 to 20 g, depending on added water. Until then the lower, more common
kind is used: 10 g for extra-firm tofu and 14 g for shrimp.

**Recipes** state their own on Food.com, and its nutrition adds up: protein,
carbohydrate and fat account for the calories in 98% of them. Everything else is
estimated. Each line becomes an item and a weight in grams, then USDA values give
protein and calories.

About 250 foods, among them all that carry much protein, have their USDA food
picked one by one. Matching by name goes wrong too often: "flour" finds soy flour,
and "bacon" finds a meatless one. Everything else uses an average for its shelf.

Checked once on 7,111 Allrecipes recipes that state their protein and weren't used
for tuning:

| Recipes | Typical error a serving | Guessing the middle | "25 g or more" is right | Finds |
| --- | --- | --- | --- | --- |
| All | 1.2 g | 6.0 g | 83% | 73% |
| 10 g or more, every ingredient known | 2.9 g | | 80% | 85% |
| Indian (33 recipes) | 2.4 g | 9.0 g | | |

An estimate with an unknown ingredient reads low, so those recipes are marked. The
tofu value was corrected after this test; scored again, no figure moved by more than
a point.

**The Indian set states no servings,** so its recipes are judged by protein per 100
kcal, which needs none. The bar is 5 g, the same as 25 g in a 500 kcal meal. On the
Allrecipes check, a recipe the estimate puts over the bar is over it 79% of the
time, and 96% of those over it are found. Meals from this set show "high protein"
and never a number of grams.

## From an ingredient line to a pantry item

A **pantry item** is something you'd put on a shopping list. Two names are the same
item when either would do without changing the list: yellow and red onions are
*onion*, and lemon zest is *lemon*, but almond milk isn't *milk*. The same thing
made from another animal is another item, so turkey bacon isn't *bacon*. The table
has 588 items, each on a shelf, with about 2,400 other names for them.

A line is matched in this order, and stops at the first that works:

1. The name as written, made singular.
2. The name without words that don't change what you'd buy: sizes, cuts, brands,
   "fresh", "low-fat". "Lemon, juice of" is *lemon*. As few words go as possible,
   so "whole canned tomatoes" is *canned tomatoes* and not *tomato*. Some words go
   on some shelves only: dried basil is *basil*, but dried blueberries aren't
   *blueberries*.
3. The last words of the name, if the words before them are safe to ignore. A
   flavor in front of "bagel" or "pudding mix" is. In front of "milk", "butter",
   "flour" or "oil" it isn't, so "hazelnut butter" stays its own item. An animal
   never is, so "lamb steaks" aren't *beef steak*.

Anything else stays an item of its own that no pantry holds. That is the safe side.

### How well it works

Checked once on 400 names drawn at random after the matcher was frozen, and labeled
before it ran on them:

| Names | Right | Missed | Wrong item |
| --- | --- | --- | --- |
| 150 drawn by how often recipes use them | 95.3% | 4.0% | 0.7% |
| 150 drawn evenly from the rest | 79.3% | 20.0% | 0.7% |
| 100 from the Indian set, by use | 89.0% | 10.0% | 1.0% |

With this few names, the first row is good to about 3 points and the others to
about 6.

A missed name only hides something; a wrong one is worse. The trial's matcher put
4.0% of the long tail on a wrong item, on its own test of 150 names. It read
halibut steaks as beef and water-packed artichokes as water; the rules about
animals, dried food and dropping few words came from going through its mistakes. The
three wrong ones left are almond flour (as almonds), green coriander (as the spice)
and wheat flour, which in Indian recipes means whole wheat.

Counted over every line, 97% of Food.com's ingredients and 93% of the Indian set's
land on an item. The labels are a single judgment that nobody has double-checked.

In the trial, matching by similarity instead, with letters or with a small language
model's embeddings, was right on 87% and 89% of the common names, where the rules got
96%. Run only on the names the rules missed, the embeddings added 0.6 points on common
names and 3.4 on the tail. That's a later improvement, not a requirement.

The table also finds the items in 122,580 meals to learn pairings from, and turns
what you type into the pantry into an item.

## Where the data comes from

| Dataset | Holds | Terms it states | Use |
| --- | --- | --- | --- |
| [Food.com, 2019](https://www.kaggle.com/datasets/shuyangli94/food-com-recipes-and-user-interactions) | 231,637 recipes, 1.13 million ratings | © original authors | **Main source** |
| [Indian recipes](https://www.kaggle.com/datasets/sooryaprakash12/cleaned-indian-recipes-dataset) | 5,938 recipes with amounts; no nutrition or servings | Unknown | **Second source** |
| [USDA SR Legacy](https://fdc.nal.usda.gov/download-datasets.html) | 7,793 foods | Public domain (CC0) | **Nutrition** |
| [Food.com, 2020](https://www.kaggle.com/datasets/irkaal/foodcom-recipes-and-reviews) | 522,517 recipes | CC0, claimed by the uploader | Servings only |
| [Allrecipes sample](https://github.com/rfordatascience/tidytuesday/tree/main/data/2025/2025-09-16) | 14,426 recipes with amounts and protein | CC0, claimed by the packager | Checking the protein estimate; never shipped |
| [Wikibooks Cookbook](https://huggingface.co/datasets/gossminn/wikibooks-cookbook) | 3,895 recipes, a third with servings | CC BY-SA 4.0 | Not now; the only one a public release could use |
| [RecipeNLG](https://huggingface.co/datasets/mbien/recipe_nlg) | 2.2 million recipes | Non-commercial research only | Not used |

**The bigger Food.com file is worse.** It keeps only the ingredients the site had
turned into links. Of the 231,323 recipes in both files, 78% lose at least one
ingredient there. In the quick, well-rated, high-protein meals, 77% lose one that
isn't salt, oil or another staple. Pairings counted there would miss them too, and
a recipe would look ready when it isn't.

### Licenses

The recipes are used to count pairings, for a personal app. The repo holds the
code, the checksums of the downloads and a small sample written for it. It never
holds the recipes, the counts or the built file. The phone's file has numbers in it
and no recipe text, but whether that's enough for a release to anyone else is a
question to settle before one, not now.

## The phone's file

SQLite, kept beside the app's database and never merged with it. `python -m meals build`
makes it, and [`food.sql`](../../ml/meals/food.sql) describes every column.

| Table | Holds |
| --- | --- |
| `about` | How many meals were counted |
| `item` | Pantry items: shelf, part in a meal, if it's always at home, and how many meals use it |
| `item_name` | The 2,959 names they go by, so what you type finds its item |
| `pair` | Two items and how many meals use both |
| `serving` | A serving of each protein, base and rich extra, its USDA food, protein and calories |
| `style` | The hand-written styles: title, how to cook, and if a spoon of oil is counted |
| `style_need`, `style_nice`, `style_base`, `style_adds` | What each needs, with swaps, and what goes with it |
| `style_protein` | How many real meals back each pairing, and their usual minutes |

It takes 0.77 MB, and 0.6 of that is the 44,501 pairs seen five times or more. **A pair
that isn't in the file counts as never seen, not as unknown.** Two common foods nobody cooks together are
a warning, and treating them as neutral cost 1.2 points on the meals used for tuning.
That's why the file holds counts, and the phone works out the fit: scored that way, it
does as well as with every pair.

- **It's enough on its own.** In 300 random kitchens, the ideas made from the file were
  the same as those made from the downloads, word for word.
- **The same downloads give the same file,** byte for byte, as long as the same version of
  SQLite writes it. The build prints its SHA-256.
- **Items have numbers in it, to keep the pairs small.** They change when the item table
  grows, so the app's own database has to remember items by name.

### The check

The build checks a file before putting it in place, and the phone has to do the same, however
the file gets there. One that fails changes nothing. In this order:

1. It's a food file, all of it is there, and its format is one the reader knows. A copy of the
   app's own log is told apart.
2. Its tables are exactly that format's, and every row keeps their rules.
3. It passes 14 more rules that tables can't express, such as no pair being seen more often
   than either of its items. They're queries in [`phone.py`](../../ml/meals/phone.py), so the
   phone can use them as they are.
4. Every blank in a sentence has something to fill it, and a kitchen with everything gives
   ideas.

SQLite's own check has two holes, found by breaking files on purpose. Opened to read only, it
skips the tables' rules and still says "ok", so the check needs a copy it could write to. And
it opens a file that was cut short, with zeros for the missing part, so the length has to be
compared with the one in the header.

This isn't a checksum: a changed letter in a food's name gets through.

## Recipes, later and only if missed

A "show me a recipe like this" link under an idea is possible, and was tried far
enough to know it works. It isn't in the first version.

**It takes two sources, because Food.com is narrow.** From 231,637 recipes to the
ones that suit a weeknight:

| Kept | Food.com | | Kept | Indian set |
| --- | --- | --- | --- | --- |
| All | 231,637 | | All | 5,938 |
| Servings stated | 149,421 | | Indian cuisines | 4,117 |
| A meal, not a dessert, drink or sauce | 78,975 | | A dish, not a side, sweet or drink | 3,486 |
| 5 to 45 minutes | 48,142 | | 5 to 45 minutes | 2,045 |
| At most 12 ingredients | 40,435 | | At most one unknown ingredient | 1,865 |
| 200 to 900 kcal a serving | 28,809 | | At most 15 ingredients | 1,631 |
| 25 g of protein or more | **11,912** | | 5 g of protein per 100 kcal or more | **460** |

Only 28 of the well-rated Food.com meals are tagged Indian. The second source is
small, but goes further: with the best 40 items, and herbs and spices optional, 55%
of it can be cooked, against 9% of the Food.com meals.

**Recipes with no servings are left out.** When Food.com lists a yield such as
"1 loaf" instead, its nutrition covers the whole batch: 16% of those recipes claim
over 1,500 kcal a serving, against 1 to 2% of the others. Recipes that state neither
look normal, but there's nothing to check them against, so they're out too.

In a trial file of 18,256 recipes (12 MB), finding what a pantry can make took 20 ms
on a PC once the search started from the pantry, against 430 ms for checking every
recipe. That is exact and fast enough, so MinHash isn't needed.

## Where the code goes

- **`ml/`:** Python 3.12, with versions pinned. The table of items, the styles, the
  matcher, the pairings, the protein estimate, the build and the reports, each with
  tests. The labeled names are in the repo, since they're ours.
- **`ml/sample/`:** 40 recipes written for the repo, so tests and CI run without any
  download.
- **The phone** never parses ingredient lines. It reads the built file and puts the
  ideas together itself, since only it knows the pantry.

USDA's October 2026 Foundation Foods CSV download is missing its table of foods, so
the build uses SR Legacy, which is final and won't change.

## Built in this order

1. The item table, the matcher and the labeled names.
2. The pairings and their test.
3. The styles and proteins, and a command that prints ideas for a pantry.
4. The build, the file's own check, and the sample.
5. The protein estimate for recipes, only if recipes come.

## Not in this spec

- Any screen, the protein tally and receipts.
- Barcodes, which come after the pantry. A scan will put the product in the pantry with
  the numbers on its label. The lookup sends only the barcode, never the pantry, what was
  eaten or anything about you, and the answer is kept on the phone, so each product is
  looked up once.
- Prices. No source was looked at; you can put cheap foods first by hand.
- Writing ideas with a language model.
- Allergies. The matcher can be wrong, so it must never be what keeps someone safe.
