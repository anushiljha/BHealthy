# Program spec

The format of a training plan the app imports: workouts, supersets, rep ranges,
rest, cues, swaps, drop-set rules, gyms, warm-ups and how effort changes week by
week. A plan is written once as a JSON file, checked, and imported on the phone.
The app never parses a plan from prose.

This is version 1.4. It covers lifting, and [walk-runs](#walk-runs) and a
[home routine](#the-home-routine) for a plan that has them.

| File | What it is |
| --- | --- |
| `docs/specs/program.schema.json` | The JSON Schema: the shape of a plan file, with every field's limits |
| `tools/validate_plan.py` | Runs the schema, then the checks a schema can't express |
| `tools/test_validate_plan.py` | Tests: the sample passes, and each kind of mistake fails |
| `Packages/CoreEngine/Sources/CoreEngine/PlanCheck/` | The same checks in the app, reading the same schema |
| `samples/sample-plan.json` | The sample plan in this format; `sample-plan.md` is the same plan to read |

## A plan file at a glance

| Key | Holds | Needed |
| --- | --- | --- |
| `spec_version` | `"1.4"`; `"1.3"` for a file without `routine`, `"1.2"` for one without `walk_run` either, `"1.1"` without `loaded_with`, `"1.0"` without `weekly_target` as well | Yes |
| `name`, `notes` | The plan's name, and anything to show but not compute | Name |
| `units` | `"lb"`; pounds are the only unit for now | Yes |
| `restart_after_days_off` | Days off before the app asks to restart the rotation; 7 if left out | No |
| `weekly_target` | Lifts a week, Monday to Sunday: `floor` makes a good week and `full` a full one, each 1 to 6. Left out, `full` is one pass through the phase's rotation, up to 6, and `floor` one below it | No |
| `phases` | Parts of the plan, each with its own rotation of workouts | Yes |
| `weeks` | How sets and effort change from week to week | Yes |
| `progression` | When to add weight, and when to back off | Yes |
| `rest` | Default rest between exercises and rounds | Yes |
| `gyms` | Where you train, and which workout each gym runs instead | Yes |
| `warmups` | Warm-up checklists | No |
| `walk_run` | A running plan in stages | No |
| `routine` | A short routine for home | No |
| `workouts` | Blocks of exercises, in order | Yes |
| `exercises` | Every exercise once, including swaps | Yes |

## A short example

Workout A's first superset in the sample, and the two exercises it uses:

```json
{
  "rest": { "within_round": [60, 90], "after_round": 120 },
  "slots": [
    { "exercise": "barbell-back-squat", "sets": 3, "reps": [6, 8],
      "cue": "Brace before every rep.", "swaps": ["goblet-squat"] },
    { "exercise": "lat-pulldown", "sets": 3, "reps": [10, 12],
      "cue": "Pull your elbows toward your back pockets.", "swaps": ["band-assisted-pull-up"] }
  ]
}
```

```json
{ "id": "barbell-back-squat", "name": "Barbell back squat", "load": "total" },
{ "id": "lat-pulldown", "name": "Lat pulldown", "load": "total", "drop_sets": true }
```

The block is first in the workout, so the app labels it A, and its slots A1 and
A2. Rest runs 60–90 s after A1 and 2 minutes after A2, instead of the plan's
default, because the pair opens with a barbell lift.

## Conventions

- **Ids** are lowercase words joined by hyphens, such as `lat-pulldown`, up to 48
  characters. Logged sets point at ids, so an id stays the same when you rename
  the exercise or workout it names. Ids are unique within their list.
- **A number or a pair:** sets, targets, RIR, rest and week numbers take one
  number (`3`) or a `[min, max]` pair (`[10, 12]`), the way a plan writes
  "3 × 10–12". The min can't be above the max.
- **Keys** are in `snake_case`, like the database columns.
- **Text** has limits: names up to 80 characters, cues up to 400, notes up to
  2,000. Lists have limits too, such as 300 exercises and 12 blocks a workout.

## Exercises

Each exercise is listed once, and slots and swaps point at it by id. Whatever is
true of the exercise everywhere lives here; what changes by workout lives in the
slot.

| Field | Meaning | If left out |
| --- | --- | --- |
| `id`, `name` | Its id and the name the app shows | Needed |
| `load` | What the logged weight means; see below | Needed |
| `loaded_with` | What you load: `plates`, `pin` or `dumbbell` | A dumbbell for `per_hand`, else a pin |
| `per_side` | Reps and times count for each side, as in a one-arm row | `false` |
| `drop_sets` | A set may carry drops: lower weights done straight after, still one set | `false` |
| `weight_step` | The starting step of the ± control: 0.5, 1, 2.5 or 5 lb | 5 |
| `notes` | Setup or form notes, shown with the exercise | None |

| `load` | The logged weight is | Used for |
| --- | --- | --- |
| `per_hand` | One dumbbell's weight | Dumbbell exercises |
| `total` | Everything on the stack, or the one weight you hold. With `plates`, one side, without the bar | Barbells, machines, cables, a goblet squat |
| `assistance` | Help from an assist machine, so lower is stronger | The assisted pull-up |
| `bodyweight` | Any added weight, usually 0 | Push-ups, planks, dead bugs |

A bodyweight exercise can't have drop sets, and an exercise with drop sets must
be counted in reps wherever it appears.

The app remembers your own weight step for each exercise at each gym; the file
only sets where it starts.

## Workouts, blocks and slots

A **workout** has an `id`, a `name`, an optional length in `minutes`, an optional
`warmup`, its `blocks` in order, an optional `finisher` (such as "10 min of easy
cycling", shown but not logged in this version) and optional `notes`.

A **block** is one exercise done as straight sets, or two or more done as a
superset: one set of each per round, then repeat. Blocks are labeled by position,
A, B, C…, and a block with more than one slot numbers them A1, A2. Labels aren't
written in the file, so two blocks can never both be B.

A **slot** is one exercise's place in a block:

| Field | Meaning |
| --- | --- |
| `exercise` | The exercise's id |
| `sets` | A number, or a pair such as `[2, 3]` |
| `reps`, `seconds`, `meters` or `steps` | The target, exactly one of them |
| `rir` | Target reps in reserve for every set of this slot, replacing the week's |
| `last_set_rir` | Target for the last set only, when it should differ from the rest |
| `cue` | One line of form advice for this slot |
| `swaps` | Exercise ids to use instead, best first, with the same sets and target |

**Rest** has two parts. `within_round` is the rest after each exercise of a round
except the last, such as after A1. `after_round` follows the last exercise of a
round, such as after A2, and every set of a single-exercise block. The plan sets a
default, and any block can replace it. The rest timer counts down to the top of
the range and turns green at the bottom.

## Effort, week by week

`weeks.types` lists the kinds of week a plan uses. Each has a target `rir` and
may cap the sets:

| Field | Meaning |
| --- | --- |
| `rir` | Target RIR for every set whose slot sets none |
| `rir_overrides_slots` | `true` makes this RIR replace the slots' own too, as in an easing-in or lighter week |
| `max_sets` | Caps every slot at this many sets |

On a pair of sets such as `[2, 3]`, `max_sets` caps both ends.

`weeks.default_type` names the type for every ordinary week, and
`weeks.calendar` lists only the weeks that differ, such as
`{ "weeks": 1, "type": "ease-in" }`. Weeks are counted from the first logged
session. `weeks.length` is how long the plan runs, for showing "week 3 of 8"; the
plan carries on after it. A week type the calendar doesn't use is kept for weeks
you pick yourself, such as a lighter week when your joints ache.

The target RIR for a set is the first of these that applies:

1. The week's `rir`, if the week type has `rir_overrides_slots`.
2. The slot's `last_set_rir`, on its last set.
3. The slot's `rir`.
4. The week's `rir`.

## Gyms and backups

Exactly one gym is the `default`. A gym's `substitutes` maps a rotation workout
to the one to run there instead: `{ "a": "backup" }` means "at this gym, do the
backup workout when A is up". A gym without substitutes runs the rotation as
written. You train at one gym per day.

## Warm-ups

A warm-up is a checklist you can tick or skip; nothing in it is logged as a set.
Each item has a `name`, an optional `dose` as written ("5 min", "4 per side") and
an optional `cue`. `ramp_up` adds lighter sets on the workout's first exercise as
a percent of its working weight, such as 50% × 8 then 75% × 4. The app works out
the weights from last session's working weight, rounded to the exercise's step.

## Walk-runs

`walk_run` is a running plan that starts with a little jogging between walks. How the app
uses it is in [the walk-run spec](walk-run.md).

```json
"walk_run": {
  "warmup_seconds": 240,
  "cooldown_seconds": 240,
  "runs_per_stage": 3,
  "stages": [
    { "id": "run-1", "rounds": 5, "jog_seconds": 60, "walk_seconds": 150 },
    { "id": "run-6", "rounds": 1, "jog_seconds": 1500 }
  ],
  "cues": { "jog": "Slow enough to talk." }
}
```

| Field | Meaning |
| --- | --- |
| `warmup_seconds`, `cooldown_seconds` | Walking before the first jog and after the last round; 0 for none |
| `runs_per_stage` | Whole runs at a stage before the next one is suggested. A plan that says "a week, three times" means 3 |
| `stages` | In the order you go through them, each with an `id` that logged runs point at |
| `rounds`, `jog_seconds`, `walk_seconds` | A jog and then a walk, this many times. The last round's walk counts too. One round without a walk leaves `walk_seconds` out; more than one round needs it |
| `cues` | A line shown while you `warmup`, `jog`, `walk` or `cooldown`, each optional |

Times are whole seconds, as rest is. Logged runs keep a copy of their stage, so changing
one never rewrites a run.

## The home routine

`routine` is a short list of moves for home, on any day. How the app uses it is in
[its spec](home-routine.md).

```json
"routine": {
  "name": "Core and back",
  "minutes": 7,
  "moves": [
    { "name": "Superman", "dose": "2 × 12", "cue": "Chest and thighs up, eyes on the floor." },
    { "name": "Plank", "dose": "2 × 35 s", "hold": { "seconds": 35, "times": 2 } }
  ]
}
```

A move has a `name`, and optionally a `dose` as written and a `cue`. `hold` is for a move
you hold still: the app times each one, `times` of them in a row. Two rounds on both
sides is 4 times. Nothing here is logged as a set, so moves need no id.

## Phases and the rotation

A phase has an `id`, a `name`, a `rotation` and optional `notes`. Workouts in the
rotation come in order whatever the weekday, so a missed day never skips one. You
start in the first phase and move to a later one by hand. After
`restart_after_days_off` days without a session, the app asks before going back
to the start of the rotation.

## Progression

`progression.method` is `double_progression`, the only method so far: keep a
weight until every set reaches the top of its range, then add the exercise's
weight step next session and work back up the range. For an `assistance`
exercise the step comes off instead. The optional `deload` drops the weight by
about `percent` after `after_failed_sessions` sessions in a row with a failed set
on that exercise. Anything else a plan advises goes in `notes`. The rules engine
reads these settings; the file doesn't hold rules of its own.

## Fixed rules, the same for every plan

These were decided for the app, so no plan file can change them:

- Week 1 starts with your first logged session.
- A set fails when its reps fall below the bottom of the range. Partial reps
  never count.
- Drops belong to their set, which still counts as one.
- Warm-up sets are never logged.
- RIR is asked after every set.

## Versions

`spec_version` is major.minor. A minor version only adds optional fields, so
older files stay valid; 1.1 added `weekly_target`, 1.2 `loaded_with`, 1.3 `walk_run` and
1.4 `routine`. A major version may change or remove fields, and the app refuses a major
version it doesn't know, saying why.

Unknown keys are errors, so a typo such as `"repz"` fails loudly instead of being
ignored. The cost is that an app older than the file refuses it and asks to be
updated; with one person writing both, that's the safer side.

## Checking a file

```
pip install -r tools/requirements.txt
python tools/validate_plan.py samples/sample-plan.json
python -m pytest tools
```

The validator runs the schema, then checks that every id a file points at exists,
that ids are unique, that no pair has its min above its max, that exactly one gym
is the default, that substitutes name rotation workouts, that calendar weeks don't
overlap, that a stage with several rounds has walks between them, and the drop-set
rules above. It warns about exercises, warm-ups and
workouts nothing uses. It refuses files over 1 MB, a key written twice
in one object, `NaN` or `Infinity`, and a whole number written with a point
(`3.0` where `3` belongs), which JSON Schema would let through.

A plan file can start with `"$schema": "../docs/specs/program.schema.json"` (a
path to the schema from the file). Editors such as VS Code then check the file as
you type; the app ignores the line.

The app runs the same checks (`PlanCheck` in `Packages/CoreEngine`) before it
writes anything, and saves a file that passes in one transaction, so a bad file
changes nothing. It reads this schema itself, from a copy in `ProgramSchema.swift`
that a test keeps identical: after changing the schema, paste it there too. The
two sets of tests cover the same mistakes, so a file that passes on the PC passes
on the phone.

## How this format was chosen

**JSON with a JSON Schema.** YAML is easier to write by hand but turns `no` into
false and breaks on indentation, and Swift can't read it without a package. A
reader for any plan written in prose was ruled out earlier: the plan is converted
once and checked by hand.

**Exercises listed once, pointed at by id.** The same exercise appears in many
workouts; repeating its load and drop-set rule in each would let copies disagree.
The layout matches the planned tables: exercise, workout, block, slot and swap.

**Slugs for ids,** rather than numbers, which shift when a file is edited, or
names, which change when you rename something.

**`snake_case` keys,** to match the database columns and the Python tools. Swift
reads them with one decoder setting. camelCase was the other option.

**A number or a pair,** written the way the plan reads, rather than
`{ "min": 10, "max": 12 }` objects everywhere.

**One target per slot.** Reps alone can't describe a plank or a carry.

**Week types plus a calendar of exceptions,** rather than an entry for every week
(a long plan would repeat the same entry week after week) or easing-in and lighter weeks
built into the app. A lighter week keeps its sets and lowers the effort; halving
the sets was dropped, since no plan wanted it.

**Swaps per slot, best first.** A plan's alternatives for the same exercise can
differ by day. Swapping in the app comes later, but the data is here now, so
adding it needs no change to the format.

**Left out for now:**

- *Equipment lists for gyms and exercises.* Plans name their backups and swaps
  outright, so nothing needs to work them out yet. They can arrive later as
  optional fields.
- *A rules language for progression.* A few named settings the rules engine reads
  are easier to test than a language for writing rules.
- *The core progression and daily steps.* A later minor version can add them as optional
  sections, as 1.3 did walk-runs and 1.4 the home routine.
