# Food data

Where recipes come from, how "2 lbs boneless, skinless chicken breasts, cubed"
becomes *chicken breast*, how much protein a meal has, and which meals come first.
It covers the data and the logic only. The pantry and meal screens get their own
spec, and nothing here ships before the gym app is in daily use.

Every number below was measured on the real datasets in December 2026. The trial
code isn't in the repo; the pipeline in `ml/` is built from this spec.

## What has to hold

1. The app never says you can cook something when a main ingredient is missing.
   Hiding a meal you could have cooked is the smaller mistake.
2. Every protein number says where it came from: stated by the recipe, or
   estimated.
3. No recipe text, and nothing built from it, enters this repo.
4. One command rebuilds the recipe file from the raw downloads, and the same
   downloads always give the same file.
5. It all works offline. Nothing about your pantry or your choices leaves the phone.

## Where the recipes come from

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
isn't salt, oil or another staple. Built on that file, the app would break the
first rule most of the time.

**Two sources, because Food.com is narrow.** From 231,637 recipes to the ones that
suit a weeknight:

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
small, but goes further on a small pantry (see below).

**Recipes with no servings are left out.** When Food.com lists a yield such as
"1 loaf" instead, its nutrition covers the whole batch: 16% of those recipes claim
over 1,500 kcal a serving, against 1 to 2% of the others. Recipes that state neither
look normal, but there's nothing to check them against, so they're out too.

### Licenses

The recipes are for personal use. The repo holds the code, the checksums of the
downloads and a small sample written for it, never the recipes or the built file.
A release to anyone else has to drop both recipe sets and start from an openly
licensed one, which today means Wikibooks.

## From an ingredient line to a pantry item

A **pantry item** is something you'd put on a shopping list. Two names are the same
item when either would do without changing the list: yellow and red onions are
*onion*, and lemon zest is *lemon*, but almond milk isn't *milk*. The table has
about 480 items, each on a shelf, with about 3,000 other names for them.

A line is matched in this order, and stops at the first that works:

1. The name as written, made singular.
2. The name without words that don't change what you'd buy: sizes, cuts, brands,
   "fresh", "low-fat". "Lemon, juice of" is *lemon*.
3. The last words of the name, if the words before them are safe to ignore. A
   flavor in front of "bagel" or "pudding mix" is. In front of "milk", "butter",
   "flour" or "oil" it isn't, so "hazelnut butter" stays its own item.

Anything else stays an item of its own that no pantry holds. That is the safe side.

### How well it works

Checked once on 300 names drawn after the matcher was frozen, and labeled before
it ran on them:

| Names | Right | Missed | Wrong item |
| --- | --- | --- | --- |
| Drawn by how often recipes use them | 96.0% | 3.3% | 0.7% |
| Drawn evenly from the long tail | 75.3% | 20.7% | 4.0% |
| Long tail, without the third step's guard | 82.0% | 7.3% | 10.7% |

The guard gives up some right answers to cut wrong items from 10.7% to 4.0%, which
is the trade the first rule asks for. The labels are a single judgment that nobody
has double-checked. The table has grown since the test: the same names now give 97%
and 76% right, with 0.7% and 4.7% wrong.

Matching by similarity instead, with letters or with a small language model's
embeddings, was right on 87% and 89% of the common names. Run only on the names
the rules miss, the embeddings add 0.6 points on common names and 3.4 on the tail.
That's a later improvement, not a requirement.

## Protein

- **Food.com:** the recipe's own number. Its nutrition adds up (protein,
  carbohydrate and fat account for the calories in 98% of recipes).
- **Everything else:** estimated. Each line becomes an item and a weight in grams,
  then USDA values give protein and calories.

About 250 foods, among them all that carry much protein, have their USDA food
picked one by one. Matching by name goes wrong too often: "flour" finds soy flour, and "bacon"
finds a meatless one. Everything else uses an average for its shelf.

Checked once on 7,111 Allrecipes recipes that state their protein and weren't used
for tuning:

| Recipes | Typical error a serving | Guessing the middle | "25 g or more" is right | Finds |
| --- | --- | --- | --- | --- |
| All | 1.2 g | 6.0 g | 83% | 73% |
| 10 g or more, every ingredient known | 2.9 g | | 80% | 85% |
| Indian (33 recipes) | 2.4 g | 9.0 g | | |

An estimate with an unknown ingredient reads low, so those recipes are marked.

**The Indian set states no servings,** so its recipes are judged by protein per 100
kcal, which needs none. The bar is 5 g, the same as 25 g in a 500 kcal meal. On the
Allrecipes check, a recipe the estimate puts over the bar is over it 79% of the
time, and 96% of those over it are found. Meals from this set show "high protein"
and never a number of grams.

## The pantry

You mark about 40 things as in or out. Staples (salt, pepper, water, oil, sugar,
flour) are assumed. Herbs, spices and splashes, such as wine or a squeeze of
lemon, are **optional**: a meal that lacks them still counts, and names them.

| Meals you can cook now | 20 items | 40 items | 60 items | 80 items |
| --- | --- | --- | --- | --- |
| Food.com, every ingredient needed | 1% | 4% | 9% | 15% |
| Food.com, herbs and spices optional | 3% | 9% | 17% | 26% |
| Indian set, every ingredient needed | 5% | 26% | 47% | 68% |
| Indian set, herbs and spices optional | 26% | 55% | 76% | 89% |

The items were picked to cover these same meals, so this is the best case. Making
herbs and spices optional doubles what 40 items can do: 1,047 Food.com meals and
230 from the Indian set. Another 2,762 and 132 are one item short, which is where
"buy one more thing" comes from. That needs only a count, not association rules.

## Which meals come first

A plain score, worked out on the phone from numbers you can see: what's missing,
protein, time, how many people liked it, and how close its ingredients are to
meals you've liked. The meal card can always say why it's there.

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
model would add weight to the app for a gain nobody would notice. The comparison
is kept as a report in `ml/`, with this result.

## The recipe file

SQLite, opened read-only beside the app's database, never merged with it.

| Table | Holds |
| --- | --- |
| `item` | Pantry items: name, shelf, whether it's optional |
| `recipe` | Name, minutes, calories, protein, where the protein came from, likes, how many items it needs |
| `recipe_item` | Which recipe uses which item, indexed from both sides |
| `recipe_body` | Ingredients and steps, compressed, read only when a meal is opened |

`recipe.needs` is stored so the search can start from the pantry: count each
recipe's items you have, and subtract. In a trial file of 18,256 recipes (12 MB),
that took 20 ms on a PC, against 430 ms for checking every recipe. That is exact
and fast enough, so MinHash isn't needed.

It reaches the phone the way a plan first does: picked in Files, checked, then put
to use. A file that fails the check changes nothing.

## Where the code goes

- **`ml/`:** Python 3.12, with versions pinned. The table of items, the matcher,
  the protein estimate, the build and the reports, each with tests. The labeled
  names are in the repo, since they're ours.
- **`ml/sample/`:** about 40 recipes written for the repo, so tests and CI run
  without any download.
- **The phone** never parses ingredient lines. It reads the built file.

USDA's October 2026 Foundation Foods CSV download is missing its table of foods, so
the build uses SR Legacy, which is final and won't change.

## Built in this order

1. The item table, the matcher and the labeled names.
2. The protein estimate and its check.
3. The build, the file's own check, and the sample.
4. The ranking report.

## Not in this spec

- Any screen, the protein tally, barcodes and receipts.
- Prices. No source was looked at.
- Rewriting recipes with a language model.
- Allergies. The matcher can be wrong, so it must never be what keeps someone safe.
