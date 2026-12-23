# Labeled names

Ingredient names, each with the pantry item a person would pick for it. They are
what the matcher is scored on.

| Column | Holds |
| --- | --- |
| `drawn` | `common`: picked by how often recipes use the name. `tail`: picked evenly from the rest. `indian`: picked by use from the Indian recipe set |
| `name` | The name as the recipe has it |
| `answer` | The item. `a/b` when either will do, `a+b` when it's both, empty when it isn't food |

An answer that isn't in the pantry table, such as quail eggs, means the name should
stay an item of its own.

**`test.csv`** (400 names) was drawn at random from all 14,942 Food.com names and
all 5,024 in the Indian set, after the table and the rules were frozen. Every name
was labeled before the matcher ran on it. Some of the names had been seen while the
table was written: the test says how well the table covers these recipes, not how
well it would do on a list nobody has looked at.

**`practice.csv`** (750 names) is what the rules were worked out on, so its scores
are too good to quote.

The labels are one judgment, and nobody has double-checked them.

Once names from the test have been used to improve the matcher, they're practice.
Move them over and draw new ones before quoting a new score.
