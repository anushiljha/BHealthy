# Database schema

Everything the app keeps lives in one SQLite file: the plans you imported, every
session with its sets and drops, every run and home routine, body weight and your settings. Only
`Packages/Persistence` opens it (see [decision record 2](adr/0002-sqlite-with-grdb.md)).
The tables are written by hand in SQL, in numbered migrations that are never
edited once shipped. This page describes migrations 1 to 8, in
`Packages/Persistence/Sources/Persistence/Migrations/`. Migrations 2 and 3 only add
columns to `settings`: `your_name` and `goal_weight`, then `plan_url`,
`plan_checked_at` and `plan_digest`. Migration 4 is for the new live session: three
columns on `session_exercise`, and the tables `machine_load` and `kept_swap`.
Migration 5 adds `body_weight_unit` to `settings`. Migration 6 gives `body_weight` an
`id`, so a day can hold several, and adds `added_later` to `session`. Migration 7 adds
the table `run`, and migration 8 the table `routine`.

## The tables at a glance

```mermaid
erDiagram
    plan_version ||--o{ session : "logged under"
    plan_version ||--o{ exercise : "last had"
    session ||--|{ session_exercise : "lays out"
    exercise ||--o{ session_exercise : "done as"
    session_exercise ||--o{ logged_set : "logs"
    logged_set ||--o{ set_drop : "trails"
    exercise ||--o{ weight_step : "steps at a gym"
    exercise ||--o{ machine_load : "loads at a gym"
    exercise ||--o{ kept_swap : "is swapped for"

    plan_version {
        INTEGER id PK
        TEXT imported_at
        TEXT document "the plan file, JSON"
        TEXT name "generated from document"
        TEXT spec_version "generated from document"
    }
    exercise {
        TEXT id PK "slug, such as back-squat"
        TEXT name
        TEXT load "per_hand, total, assistance, bodyweight"
        INTEGER last_plan_version_id FK
    }
    session {
        INTEGER id PK
        INTEGER plan_version_id FK
        TEXT day "YYYY-MM-DD"
        TEXT phase
        TEXT rotation_workout
        TEXT workout
        TEXT gym
        TEXT week_type
        INTEGER picked_week "0 or 1"
        TEXT started_at
        TEXT finished_at "NULL while open"
        TEXT deleted_at "set in Recently deleted"
        INTEGER added_later "0 or 1"
    }
    session_exercise {
        INTEGER id PK
        INTEGER session_id FK
        INTEGER block "0 is superset A"
        INTEGER slot "1 in block 0 is A2"
        TEXT exercise_id FK
        TEXT target_kind
        INTEGER target_low
        INTEGER target_high
        INTEGER target_single
        INTEGER planned_sets_low
        INTEGER planned_sets_high
        TEXT loaded_with "plates, pin or dumbbell"
        INTEGER sets_skipped
        INTEGER put_off "0 or 1"
    }
    logged_set {
        INTEGER id PK
        INTEGER session_exercise_id FK
        INTEGER number
        REAL weight "pounds"
        INTEGER count "reps, seconds, meters or steps"
        INTEGER rir "NULL if not picked"
        TEXT note
        TEXT logged_at
    }
    set_drop {
        INTEGER set_id PK, FK
        INTEGER number PK
        REAL weight
        INTEGER count
    }
    weight_step {
        TEXT exercise_id PK, FK
        TEXT gym PK
        REAL step
    }
    machine_load {
        TEXT exercise_id PK, FK
        TEXT gym PK
        TEXT loaded_with
    }
    kept_swap {
        TEXT workout PK
        TEXT gym PK
        TEXT exercise_id PK, FK
        TEXT swap_id FK
    }
    run {
        INTEGER id PK
        TEXT day "YYYY-MM-DD"
        TEXT stage "the plan's stage id"
        INTEGER rounds
        INTEGER jog_seconds
        INTEGER walk_seconds
        INTEGER jogged_seconds
        INTEGER seconds "without pauses"
        TEXT feel "manageable, hard, hurt; NULL until said"
        TEXT started_at
        TEXT finished_at
        TEXT saved_at "when the row last changed"
    }
    routine {
        INTEGER id PK
        TEXT day "YYYY-MM-DD"
        INTEGER moves
        INTEGER moves_done
        TEXT started_at
        TEXT finished_at
        TEXT saved_at
    }
    body_weight {
        INTEGER id PK
        TEXT day "any number a day"
        REAL pounds
        TEXT logged_at
    }
    settings {
        INTEGER id PK "always 1"
        TEXT phase
        TEXT gym
        TEXT gym_day
        TEXT picked_week_type
        INTEGER picked_week_left
        TEXT last_backup_at
        TEXT your_name
        REAL goal_weight
        TEXT body_weight_unit "lb or kg"
        TEXT plan_url
        TEXT plan_checked_at
        TEXT plan_digest
    }
```

`run`, `routine`, `body_weight` and `settings` stand alone: nothing points at them and they point
at nothing.

## Conventions

- **Every table is `STRICT`.** SQLite normally stores whatever it's given; a
  strict table refuses text in a number column, so a bug can't quietly write
  `"eight"` as a rep count.
- **Foreign keys are on**, which GRDB does for every connection. A row can't
  point at something that doesn't exist, and nothing with history can be
  deleted from under it.
- **Days** are text in the form `2026-12-18`, in your time zone, as the rules
  engine counts them. `CHECK (date(day) IS day)` refuses anything that isn't a
  real calendar day, such as February 30 or `2026-2-3`.
- **Times** are text in UTC, as GRDB writes dates: `2026-12-18 14:05:00.000`.
  They record when something happened; the rules never read them.
- **Weights** are pounds, as `REAL`. The steps (0.5, 1, 2.5 and 5 lb) are exact
  in binary, so a weight read back equals the weight written. Body weight is in
  pounds even when you enter it in kilograms: the pounds aren't rounded, so they
  turn back into the tenth of a kilogram you entered.
- **Yes or no** is an `INTEGER` that must be 0 or 1.
- **Plan ids** such as `back-squat`, `a` or `lighter` are the slugs from the plan
  file. The importer checks them in full; the `exercise` table also refuses
  anything but lowercase letters, digits and dashes.
- **The file says what it is:** `PRAGMA application_id` is `0x42484C59`, "BHLY",
  so a restore can tell a BHealthy backup from any other SQLite file before
  opening a table.

## The tables

### `plan_version`

One row per plan file imported, oldest first; the newest row is the plan in use.
`document` holds the file exactly as imported, and `name` and `spec_version` are
generated columns read out of it, so they can't disagree with it. Keeping every
version means a past session is always drawn with the plan it was logged under
(question 146).

### `exercise`

Every exercise any imported plan has had, by its plan id. Importing a plan
inserts its new exercises and updates the name, load and
`last_plan_version_id` of the ones it keeps. An exercise the new plan drops keeps
its row and its history; its `last_plan_version_id` is then older than the
newest version, which is how the Train tab knows to list it under "No longer in
the plan". Exercises are never deleted: their history points at them.

### `session`

One workout as you did it. `phase`, `rotation_workout`, `workout`, `gym`,
`week_type` and `picked_week` are what the rules engine reads, copied in when the
session starts; they are ids inside the session's plan version's document.

- **Open sessions.** `finished_at` is empty until Finish. The unique index
  `session_open` allows one open session at a time: it indexes the expression
  `finished_at IS NULL` over open rows only, so every open row has the same key,
  and a second one is refused.
- **Added later.** `added_later` is 1 for a workout logged on a later day than the one
  it's for. Its `started_at` and `finished_at` are when it was typed in, so it has no
  length; `day` is when it was done.
- **Recently deleted** (question 147). Delete session sets `deleted_at` instead of
  removing the row. Only a finished session can be deleted. Every read of history
  skips deleted sessions; restoring one clears `deleted_at`; after 30 days the
  app removes it for good when it next opens, which takes its sets with it.

### `session_exercise`

One row per slot of the session's workout, written when the session starts, so
an open session knows how many sets it has planned ("5 of 14 sets logged") and a
past one can be drawn as its own islands. `block` and `slot` say where it sits: block 0
is superset A, and slot 1 in it is A2.

The slot's target and planned sets that day are copied in, as the rules engine
asks: a later plan never rewrites what happened. `target_single` keeps whether
the plan wrote one number, such as 15, because one number has its own fail and
top marks (fails below 12, tops at 13); a check makes sure a single target's low
and high are the same.

A slot you skipped keeps its row with no sets. The engine already passes over an
exercise with no sets when it looks for "last time".

`loaded_with` is how the weight was counted that day, and empty for a bodyweight
exercise and in sessions from before migration 4. `sets_skipped` counts the sets passed over, and `put_off` is 1
while the slot waits for the end. A swap for the day needs no column: the slot's
`exercise_id` is the exercise you did.

### `logged_set`

One row per set, written the moment it's logged. `number` counts from 1 within
the slot, and a slot can't have two set 3s. `count` holds reps, or seconds,
meters or steps when that's the target; drops don't add to it. `rir` is empty
until you pick a chip, and 3 stands for "3 or more". `note` is empty or has text,
never an empty string (question 144). `logged_at` is the moment you tapped Log
(question 145), which lets a later analysis measure the rest you really took.

Whether a set failed isn't stored: it follows from `count` and the slot's target,
so storing it could only disagree with them.

### `set_drop`

The lighter weights done straight after a set, as part of it, numbered from 1.
Keyed by the set and its number, since nothing points at a drop.

### `weight_step`

Your weight step for an exercise at a gym, written when you change it with the
step pill. With no row, the step is the plan's `weight_step`. Keyed by the
exercise and the gym, so each pair has at most one.

### `machine_load`

Whether an exercise loads with plates or a pin at a gym, written when you switch it
in the lift's menu. With no row, the plan's `loaded_with` decides.

### `kept_swap`

A swap you kept: in this workout at this gym, `swap_id` is done in place of the
plan's `exercise_id`. An exercise can't be swapped for itself.

### `run`

One row per finished [walk-run](specs/walk-run.md). `stage` is the stage's id in the plan
file, and `rounds`, `jog_seconds` and `walk_seconds` are what it asked for that day, so a
run reads the same after the plan changes. That is also why it points at no
`plan_version`: nothing else of the plan is needed to show it. `jogged_seconds` is what
was done of it, never more than the stage's rounds of jogging, and at least 1, since a run
without any isn't saved. `saved_at` moves when `feel` is set or changed, so the answer
reaches [the next automatic copy](specs/automatic-backups.md). A run under way isn't
here: it's kept in the app's preferences until it's finished.

### `routine`

One row per [home routine](specs/home-routine.md) done: the day, how many moves it had and
how many of them were done, at least one. The moves themselves aren't kept, since nothing
compares them.

### `body_weight`

One row per weigh-in, any number a day. `logged_at` keeps the time of day, since
morning and evening weights differ, and orders a day's entries: the first is the one
the averages use. An entry for an earlier day has a `logged_at` on a later one. Up to
version 5 the day was the key, and logging again replaced the entry.

### `settings`

Exactly one row, `id = 1`, made by the migration; a check refuses any other id.
Its columns are typed and checked like any table's:

| Column | Holds |
| --- | --- |
| `phase` | The phase you're in, changed by hand on the You tab; empty means the plan's first |
| `gym`, `gym_day` | The gym picked on Today and the day it was picked. On another day, or when empty, it's the plan's default gym |
| `picked_week_type`, `picked_week_left` | A week type picked by hand, such as a lighter week, and the sessions it has left, as the rules engine counts them |
| `last_backup_at` | When the last backup left the phone, for "Last backup 9 days ago". In a backup file, when that backup was made |
| `your_name` | For Home's greeting, 1 to 40 characters; empty leaves it out |
| `goal_weight` | Pounds, above 0, for the flag on Home's body-weight line |
| `body_weight_unit` | What body weight and the goal are shown and typed in, `lb` or `kg`. The weights themselves stay in pounds, so analysis never needs this column |
| `plan_url` | The `https` address automatic updates read the plan from; empty means off |
| `plan_checked_at` | When a file was last read from it |
| `plan_digest` | SHA-256, in hex, of the last published file put to use |

The pairs are checked together: a gym needs its day, and a picked week needs its
count.

## Keys and query paths

Every table has a primary key. A table that other rows point at gets an
`INTEGER PRIMARY KEY`, which SQLite stores as the row's own id; a table nothing
points at is keyed by what makes a row unique (`set_drop`, `weight_step`) and stored
`WITHOUT ROWID`, so the key is the table. `body_weight` has an `id` although nothing
points at it, since two weigh-ins on a day can be the same in everything else, and `run`
follows it.

Indexes go where a screen's query goes, and nowhere else, since each one costs a
little on every write:

| Query | Used by | Index |
| --- | --- | --- |
| Sessions, newest first, skipping deleted ones | The Train tab's Sessions, the rotation's last session | `session_by_day`, on `day` for rows where `deleted_at IS NULL` |
| The open session | Today's Resume, the live session | `session_open` |
| An exercise's sessions | Exercise history, "last time", the Train tab's weights | `session_exercise_by_exercise`, on `exercise_id` |
| Weigh-ins, by day and then in the order they were logged | Home's tile and the weigh-in sheet | `body_weight_by_day`, on `(day, logged_at)` |
| Runs, by day | Today's walk-run, the next stage | `run_by_day`, on `(day, started_at)` |
| The last routine | Today's home routine | `routine_by_day`, on `(day, started_at)` |
| A session's slots, a slot's sets, a set's drops | Drawing any workout, loading history for the engine | The unique keys `(session_id, block, slot)`, `(session_exercise_id, number)` and `set_drop`'s primary key, which double as indexes |

`session.plan_version_id`, `exercise.last_plan_version_id` and the exercises in
`weight_step`, `machine_load` and `kept_swap` get no index of their own: no screen looks them up that
way, and plan versions and exercises are never deleted, which is when SQLite
would otherwise scan for rows pointing at them. A test checks with
`EXPLAIN QUERY PLAN` that each query above uses its index.

## Changing the schema

- A change is a new migration, registered after the last one in
  `AppDatabase.migrator`, with its own tests. A shipped migration is never edited:
  your phone has already run it, and would never run the edited copy.
- SQLite can add a column in place but not change one; that takes a new table,
  a copy and a rename, inside the migration's transaction.
- `docs/SCHEMA.md` changes in the same pull request.

## Reading a backup

A backup is a copy of this file, so it opens in Python for analysis. Strict
tables need SQLite 3.37 or newer, which every current Python includes.

```python
import sqlite3
import pandas as pd

con = sqlite3.connect("BHealthy-backup-2027-01-05.sqlite")
sets = pd.read_sql(
    """
    SELECT s.day, e.exercise_id, e.target_low, e.target_high,
           l.number, l.weight, l.count, l.rir, l.logged_at
    FROM logged_set AS l
    JOIN session_exercise AS e ON e.id = l.session_exercise_id
    JOIN session AS s ON s.id = e.session_id
    WHERE s.deleted_at IS NULL
    ORDER BY s.day, e.block, e.slot, l.number
    """,
    con,
)
```

## How it's checked

`Packages/Persistence/Tests` runs migration 1 on a database in memory and checks
each rule above: the tables and the file's id, one settings row, one open session,
only finished sessions deleted, real calendar days, single targets, no duplicate
set numbers, typed columns, foreign keys that refuse orphans and protect history,
deleting a session taking its sets and drops with it, several weigh-ins a day, and
each query path's index. Another test runs migration 2 on a version 1 database and
checks that its rows are unchanged, and another does the same for migration 4 on a
version 3 database with a session in it, migration 5 on a version 4 one, and
migration 6 on a version 5 one with a session and weigh-ins, and migration 7 on a version
6 one with the same, and migration 8 on a version 7 one with a run.
Switching the unit back and forth is checked to change no stored weight. These
tests need Apple's SQLite build of GRDB, so they run in the macOS CI job.

## How these were chosen

**The plan is kept whole, as its JSON document.** It is read whole, by the rules
engine, which already decodes that format. Spreading it over a dozen tables
(phases, workouts, blocks, slots, gyms, week types and so on) was the other
option: more joins to put the same value back together, and a second copy of the
program spec's structure to keep in step with the first. What history points at,
the exercises, does get its own table, so every set has a real foreign key.

**Targets are copied into each session.** With every plan version kept, a target
could in principle be read back out of the old document, but it also depends on
the week's set cap, and a history query would have to parse JSON to filter on
it. The copy is a fact about that day, not a duplicate that can drift.

**Derived values aren't stored.** A failed set, a set's volume, a session's
minutes and the plan week all follow from stored columns, so storing them would
only make room for disagreement.

**Settings are one typed row**, not a key-value table. Key-value is flexible, but
every value is text and nothing can be checked; a single row gets types, checks
and the paired rules above.

**Recently deleted is a column**, not a second table. Moving rows to a
`deleted_session` table would mean a copy of every child table too. A column
costs one condition in each history query, and the `session_by_day` index holds
only the sessions that aren't deleted.

**Weights are `REAL` pounds.** Integer tenths of a pound were the other option,
safer against rounding in general, but every step the app uses is exact in
binary, and the engine and pandas both want pounds.

**Days are text.** An integer day count would be smaller, but text sorts the same
way, reads at a glance in a backup, and works with SQLite's date functions.
