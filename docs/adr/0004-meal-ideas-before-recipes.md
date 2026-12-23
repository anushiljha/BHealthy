# 4. Meal ideas before recipes, and no trained ranker

Proposed December 22, 2026. Merging this record accepts it.

## Context

The food half of the app has to answer one question: what can I eat with what's
here? The first plan was a library of recipes, ordered by a model trained on public
ratings and shipped in the app. Before building it, the datasets were downloaded and
the hard parts tried.

- Recipes are more than what's wanted. A short idea is enough to start cooking.
- No large recipe set is openly licensed. The one labeled CC0 is a copy of a site's
  recipes, and is missing ingredients in 78% of them.
- A model trained on 1.13 million ratings barely beats showing what's popular, even
  after ten likes.
- What goes with what is learned well by counting: 83 to 86% right at telling a real
  ingredient from an equally common one, where popularity gets 51 to 54%.

## Decision

- **The app shows meal ideas:** a protein, a style, a base and a vegetable, with an
  amount, the protein and a sentence or two on how.
- **Styles are written by hand; pairings are counted** from Food.com's 2019 set and
  an Indian recipe set. The phone gets the counts, not the recipes.
- **Rules match ingredients,** and an ingredient they aren't sure of counts as
  missing.
- **USDA SR Legacy gives the nutrition,** and the label on the pack beats it.
- **A plain score orders the ideas.** No trained model ships.
- The recipes, the counts and the built file stay out of the repo.

## Alternatives

- **A recipe library first:** tried, and it works. It needs a 12 MB file, a second
  recipe source and a stricter check for avoided foods, to show more than was asked
  for. It can come later as a link under an idea.
- **Ideas from a language model:** no way to test them, and nothing to say why an
  idea is there.
- **Ingredient vectors for the pairings:** 77 to 82% right, below plain counting.
- **Collaborative filtering or a learned ranker:** tested, and not worth its size
  or its mystery.
- **The larger Food.com copy, labeled CC0:** it loses ingredients, and the label is
  the uploader's, not the authors'.
- **Embeddings for matching:** fewer right answers than the rules on their own.
  They can be added later for the names the rules miss.

## Consequences

- An idea leaves the details to you. Someone who wants exact steps has to look
  elsewhere until recipes come.
- The styles and the item table are written lists, and need care as they grow.
- The phone's file is built on a computer and imported, like a plan. It's about
  0.5 MB.
- Before the app goes to anyone else, the licenses of the two recipe sets need
  another look.

The measurements are in [the spec](../specs/food-data.md).
