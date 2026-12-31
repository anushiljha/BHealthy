# Rules engine

The logic between the plan file and the screen. Given the plan, your logged
sessions and today's date, it answers what the app needs to show: which workout
is next, which plan week it is, each slot's sets, target, effort and rest,
whether a set failed, and the weight to start with next time.

It is plain logic: no screens, no database, no clock and no Health data. That
keeps every rule testable on its own, on any computer.

| File | What it is |
| --- | --- |
| `Packages/CoreEngine/` | A Swift package: the plan's types, read from JSON, and the rules |
| `Packages/CoreEngine/Tests/` | Swift Testing tests, one file per rule area |
| `.github/workflows/ci.yml` | Runs these tests and the plan validator's on every pull request |

## Ground rules for the code

- **Pure functions over plain values.** Every rule takes what it needs as
  arguments and returns a value. Nothing is stored, nothing is read from a clock
  or a file, and the same inputs always give the same answer.
- **Days, not timestamps.** Dates are calendar days (year, month, day). The app
  turns "now" into today's day in your time zone before asking the engine, so a
  session at 11:50 pm never lands in the wrong week.
- **Portable.** The package imports nothing Apple-only, so it builds and tests on
  Windows, on Linux in CI and on the Mac unchanged. Only the JSON decoder comes
  from Foundation.
- **Swift 6 language mode**, with every type `Sendable`, so the app can run the
  engine off the main thread without data races.

## What it reads

| Input | Comes from |
| --- | --- |
| The plan | A plan file in the [program spec](program-spec.md) format, already checked by the validator |
| Your history | Logged sessions, as the app stores them; see below |
| Today | A calendar day |
| The phase and gym | Your choices: the phase you're in, and the gym you're at today |
| A picked week | A week type you picked by hand, such as a lighter week, if one is running |
| Weight steps | Your step for each exercise at each gym; the plan's `weight_step` until you change it |

The history is the part the engine can't work without. Each logged session
carries:

| Field | Meaning |
| --- | --- |
| `day` | The calendar day it was logged |
| `phase` | The phase it belonged to |
| `rotation_workout` | The rotation entry it counts as, such as `a` |
| `workout` | The workout actually done, such as `backup` when a gym substitutes it |
| `week_type` | The week type in force that day |
| `picked_week` | Whether that week type was picked by hand |
| `exercises` | Each exercise done: its id, the slot's target and planned sets that day, what it loaded with, and its sets |

Each set has a weight, a count (reps, or seconds, meters or steps if that's the
target), an optional RIR and any drops. The target and planned sets are copied
into the session when it's logged, so editing the plan later never rewrites what
happened.

A session counts once it has at least one logged set.

## Days

A gap is the number of days from one day to another: Monday the 5th to Monday
the 12th is 7. The engine counts days itself, with no calendar library, so the
answer is the same on every platform and in every time zone.

## Plan weeks

Week 1 is the 7 days starting on the day of your first logged session; week 2
starts 7 days later, and so on. Weeks keep counting through breaks. Before any
session, it's week 1. After the plan's `length`, weeks keep counting, so the app
can say "week 14, past the 8-week plan".

The week type for a day is the first of these that applies:

1. A week type you picked, while it lasts.
2. The calendar entry that covers the plan week.
3. The plan's `default_type`.

### Picked weeks

Any week type the calendar doesn't use can be picked by hand, such as a lighter
week when your joints ache. A picked week lasts **one pass through the
rotation**: the next 3 sessions in a three-workout rotation, whatever days they
fall on, because you train by rotation, not by weekday. You can end it early.

The engine treats it as a small counter: picking one starts it at the rotation's
length, each logged session takes one off, and it ends at zero.

## The next workout

You stay in a phase until you move on by hand; you start in the first one. Within
a phase:

- With no session yet in the phase, the next workout is the first in its
  rotation.
- Otherwise it's **the one you've gone longest without**. Ones not done yet come
  first, in the rotation's order after the last one done. Done in order, that is the
  rotation: A, B, C, A. After A and then C, it's B. A missed day never skips a workout.
- Only sessions since your last break of more than `restart_after_days_off` days
  count, so an old gap doesn't reorder the rotation when you come back.
- Sessions of a workout that's no longer in the rotation, because the plan changed,
  are left out. With no others, the next workout is the first.
- Any workout can be [picked by hand](log-anytime.md) instead, for today or an earlier
  day.
- At a gym with a substitute for that workout, you do the substitute, and it
  still counts as the rotation entry it replaced: a backup session on an A day
  moves you on to B.

**The restart question.** When more than `restart_after_days_off` days (7 unless
the plan says otherwise) have passed since your last session's day, the engine
also hands back the question to ask: carry on with the next workout, or restart
at the first. A session on Monday the 5th followed by one on Monday the 12th
doesn't ask; Tuesday the 13th does. Nothing restarts without your answer, and
there's no question when the first workout is next anyway.

## A slot's targets

For each slot in today's workout, given the week:

- **Sets:** the slot's sets, capped by the week's `max_sets`. A pair such as
  `[2, 3]` is capped at both ends. The app lays out the top number; the bottom is
  the least that still counts as a full session for progression.
- **Target:** the slot's reps, seconds, meters or steps, as written.
- **RIR for each set:** the order in the program spec. "The last set" means the
  last planned set, the top of the capped sets.
- **Rest after each set:** after an exercise that still has another one to come
  in the same round, the block's `within_round` rest; after the last exercise of
  a round, `after_round`. A slot with fewer sets drops out of the later rounds, so
  if A1 has 3 sets and A2 has 2, A1's third set rests like a straight set. A
  block's own `rest` replaces the plan's. There's no rest after the workout's last
  set. The timer counts down to the top of the range and turns green at the
  bottom. Skipping a set, putting a lift off or swapping it is covered by
  [the live session](live-session.md#which-lift-comes-next).

## Failed sets

A set fails when its count falls below the bottom of the target. The drops
after it don't change that; they belong to the set but don't add to its count.

A target written as **one number**, such as 15 reps, isn't all-or-nothing. It
gets a bottom of 80% of the number, rounded up, and a progression mark of 85%,
rounded up:

| Written | Fails below | Counts as the top from |
| --- | --- | --- |
| 15 | 12 | 13 |
| 12 | 10 | 11 |
| 10 | 8 | 9 |
| 8 | 7 | 7 |

For a range such as 10–12, it fails below 10 and counts as the top at 12.

A failed set marks the set and holds the weight where it is. It never lowers the
next suggestion by itself: sometimes you stop a set on purpose, and a failed set
shouldn't punish that. Only a plan's own `deload` setting lowers a weight; see
below.

## The next weight

This is the plan's double progression: keep a weight until every set reaches the
top of the range, then add the exercise's step and work back up.

### Whose "last time"

History is kept per **exercise and target**. A dumbbell press done 6–10 one day
and 8–12 another has two histories, each progressing on its own. A swap has its
own history too, under its own id. The gym doesn't matter: the same exercise is
the same weight anywhere.

How the weight was counted does matter. A `total` exercise loaded with plates is
logged as one side, and on a pin or a dumbbell as the full number, so the engine
skips sessions counted the other way: 90 a side never leads to 95 on the pin.
Sessions from before the app kept this are read the way the exercise is counted
now.

The engine looks back for the newest session with the same exercise and target,
skipping sessions in a picked week. If every match was in a picked week, it uses
the newest of those. If the exercise has never been done at this target, it
starts from the newest session at any target, with no step added. If the
exercise has never been done at all, there's no number: the app shows the plan's
advice to find a working weight in the first set.

That session's sets are also the ghost numbers on the screen, so the suggestion
and the ghosts always agree.

### The working weight

The weight most of that session's sets were done at, the heavier one on a tie.
Starting a set too heavy and dropping back, or warming into the weight on set one,
both leave the working weight where most of the work was.

### The rules, in order

1. **Bodyweight exercises** keep their added weight, usually 0. When every set
   reached the top, the app says so, so you can pick a harder version; the engine
   never adds weight to them.
2. **Add the step** when every set of that session reached the top, and at least
   as many sets were done as the bottom of the planned sets. The step is your
   step for this exercise at today's gym. On an `assistance` exercise the step
   comes off instead, never below 0.
3. **Deload**, only if the plan has a `deload` setting: after that many sessions
   in a row with a failed set at the same working weight, lower it by about that
   percent, at least one step. A changed weight starts the count again. The
   sample plan uses this; a plan without the setting never lowers a weight.
4. **Otherwise, the same weight** as last time.

RIR doesn't decide any of this. It's logged and shown after every set, and feeds
the calibration below, but reaching the top of the range is what moves a weight.

### Lighter weeks

In a picked week the suggestion is the working weight minus about 10%, rounded to
the step, and always at least one step lighter. On an `assistance` exercise,
lighter means more help, so it adds about 10% instead. Bodyweight exercises keep
their added weight.

Sessions in a picked week never move your progression: they are skipped when
looking back, so the week after picks up from your last ordinary session.

### Within a session

The first set starts at the suggestion. Each later set starts at the weight of
the set before it, whatever happened: a failed set keeps the same weight for the
next one, and if you changed the weight, the next set follows you.

### Rounding

Weights round to the nearest multiple of the step: with a 5 lb step, 46 becomes
45 and 48 becomes 50. An exact tie goes to the easier side: down, or up on an
`assistance` exercise.

## Warm-up ramp-up

When the workout's warm-up has `ramp_up`, the engine works out its weights for the
lift you start with, the workout's first unless you pick another: each step's
percent of today's starting weight, rounded to the step, at the reps written. A
step that rounds to 0, or to the working weight or more, is left out, and so is one
that lands on the same weight as the step before. With no starting weight yet, or
on a bodyweight or assistance exercise, there are no lighter sets.

## Later: RIR calibration

Specified now, built after v0.1 is in use at the gym (question 116):

- **When:** in plan weeks 4, 8, 12 and so on, at the first session of the week,
  unless that week is an easing-in or picked week.
- **Which set:** the last set of the workout's first exercise that is weighed by
  `total`, allows drop sets and is counted in reps. In practice that's a
  pin-stack machine or a cable, where going to failure alone is safe.
- **How:** at the target's top you tap your RIR guess, then keep going until you
  can't do a clean rep, and log the total. Your actual RIR was the total minus the
  reps at the moment you guessed.
- **What the engine keeps:** the average gap between guess and actual over your
  last 5 calibration sets, shown once there are 3. Adjusting the progression
  advice with it comes after that.

## Not in this slice

- Spotting when a lighter week would help, such as strength dropping two
  sessions in a row.
- Core progressions and daily steps (not in plan files yet). Walk-runs have rules of
  their own, in [the walk-run spec](walk-run.md).
- Checking the plan file in Swift; the importer does that in phase 2.

## How it's checked

Each rule area has its own test file, with hand-built plans small enough to read
in the test, and one test that reads `samples/sample-plan.json` so the Swift types
can't drift from the format. Cases include:

- the first session's week, a session on day 6 and on day 7 of a week, and weeks
  past the plan's length
- the restart question on exactly 7 days and on 8
- the rotation wrapping, one done out of turn, a substitute workout moving it on, and
  a workout removed from the plan
- a picked week lasting one rotation pass, then ending
- capped set counts, RIR order on the last set, rest in a superset where one slot
  has fewer sets, and no rest after the last set
- the one-number table above, row by row
- adding a step, taking one off for assistance, holding after a failed set, the
  deload count resetting on a new weight, lighter-week weights, and rounding ties
- history by exercise and target, the fallback to another target, and picked-week
  sessions being skipped

```
cd Packages/CoreEngine
swift build
swift test
```

The same tests run in CI on Linux for every pull request, next to the plan
validator's.

## How these rules were chosen

**Swift, in its own package.** The app is native Swift and SwiftUI (decided with
this spec), and the engine is the part that needs no iPhone, so it sits in a
local package that also builds on Windows. A Python version first was the other
option; it would have to be rewritten in Swift for the phone, and the two copies
could disagree.

**Days instead of dates and time zones.** Foundation's calendar behaves slightly
differently across platforms, and a timestamp near midnight can fall on either
side of a week line. Counting whole days avoids both.

**Reps decide progression, RIR doesn't.** It's what the plan says ("every set at
the top of the range"), and self-reported RIR is the less certain number until
calibration says how far off it runs.

**Failed sets never lower a weight by themselves.** A set is sometimes stopped
on purpose, so lowering on failure would punish a choice. Automatic lowering
after two failed sessions was the other option; plans that want it set `deload`.

**One rule for one-number targets.** Treating 15 as all-or-nothing would mark
14 as failed. Percent marks scale to any number; subtracting a fixed 3 and 2 was
the other option, and it's too loose at 8 reps.

**History per exercise and target.** The same exercise at 6–10 and at 8–12
wants different weights. One shared history per exercise was the other option,
and it would swing the weight between days.

**The next workout is the one you've gone longest without,** so one that was jumped
over comes back. The one after the last session was the first rule, and it dropped B
whenever C came straight after A. See [Log any time](log-anytime.md#how-these-were-chosen).

**A picked week lasts one rotation pass, not 7 days,** because the rotation, not
the calendar, sets your training days. About 10% lighter, rather than the same
weights or no suggestion, makes "lighter" concrete without guessing much.
