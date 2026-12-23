# 4. Recipes stay out of the repo, and a plain score ranks them

Proposed December 22, 2026. Merging this record accepts it.

## Context

Meal suggestions need recipes, a way to tell what a pantry can make, and an order
to show them in. The first plan was a model trained on public ratings and shipped
in the app. Before building it, the datasets were downloaded and the hard parts
tried.

Three things came out of that:

- No large recipe set is openly licensed. The one labeled CC0 is a copy of a site's
  recipes, and is missing ingredients in 78% of them.
- Matching ingredients and estimating protein work well enough to rely on, with
  known error rates.
- A model trained on 1.13 million ratings barely beats showing what's popular, even
  after ten likes.

## Decision

- **Food.com's 2019 set and an Indian recipe set are used for personal use only.**
  The repo gets the code that builds the recipe file, never the recipes or the file.
- **USDA SR Legacy gives the nutrition,** with the foods that carry protein picked
  one by one.
- **Rules match ingredients,** and an ingredient they aren't sure of counts as
  missing.
- **A plain score orders the meals.** No trained model ships.

## Alternatives

- **The larger Food.com copy, labeled CC0:** twice the recipes, but it would tell
  you a meal is ready when it isn't. The label is also the uploader's, not the
  authors'.
- **Wikibooks only:** openly licensed, but 3,895 recipes with no nutrition, and a
  third with servings. It stays the route to a public release.
- **RecipeNLG:** 2.2 million recipes, for non-commercial research only.
- **Embeddings for matching:** fewer right answers than the rules on their own.
  They can be added later for the names the rules miss.
- **Collaborative filtering or a learned ranker:** tested, and not worth its size
  or its mystery.

## Consequences

- The app can't be given to anyone else with these recipes in it.
- The recipe file is built on a computer and imported, like a plan.
- The item table is a written list, not learned, and needs care as recipes are added.
- If your own likes ever number in the hundreds, the ranking question is worth
  asking again.

The measurements are in [the spec](../specs/food-data.md).
