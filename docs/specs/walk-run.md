# The walk-run

A beginner's running plan goes in stages: a minute of jogging between longer walks, five
times over, and some weeks later ten minutes at a time. The app knows which stage you're
on, tells you when to jog and when to walk, and moves you up when a stage has become
manageable. Phase 3; issue #87.

Numbers here come from the sample plan.

## In the plan

`walk_run` is an optional part of [a plan file](program-spec.md#walk-runs), from version
1.3 on. A plan without it shows nothing new anywhere.

A stage is a number of rounds, each a jog and then a walk, with the plan's warm-up before
them and its cool-down after. The walk of the last round counts, so 5 rounds of 1 min
jogging and 2½ min walking take 17½ min, and 25½ with 4 min at both ends. A stage with
one round and no walk is a run without a break.

## Which stage is next

- With no run yet, the first.
- **You stay on the stage you ran last.** You move up one once you've done the stage in
  full `runs_per_stage` times and the last of them was manageable. A hard one is
  repeated, and repeating is normal.
- **After a run that hurt, you go back one,** and start counting that stage again.
- **You can pick another by hand** before you start, for a day with sore legs. An easy
  run at an earlier stage loses nothing: its runs are counted already, so one manageable
  run there and you're back where you were.
- The last stage repeats for good.

A run counts in full when all its jogging was done. One ended early, or with a jog
skipped, is kept in the log and counts for nothing here.

If a new plan no longer has the stage you ran last, you go on from the last of its
stages that has no more jogging in all than that one had, or from its first.

### Days between

The app never stops you, but it says so before you start when:

- you ran yesterday, or already today: "Legs do better with a day between runs."
- the last run hurt and two whole days haven't passed since.

## On Today

A small island of its own, under **Another workout or day** and over the lifts: its name,
the stage and how long it takes. It's there every day, whatever the workout is doing.

| When | The line under "Walk-run" |
| --- | --- |
| Nothing run today | "Stage 2 of 6, about 29 min" |
| One is under way | "On now", and the name reads "Back to your run" |
| Run today | "Done, 9 min of jogging" |

The island grows a plant for each round, as the workout's does for each lift. Tapping it
opens the run.

A run doesn't count as a lift. The week on Home, the garden and what's next in the
rotation stay about lifting.

## The run

It takes the whole screen, over the tabs, and keeps it awake. The sun crosses the sky once
from the start of the warm-up to the end of the cool-down, so how far you are can be read
from across the room. Swiping in from the left edge does what the back button does.

### Before

The stage as "5 × 1 min jog, 2½ min walk", which run at this stage it is, and how long it
takes. **Easier** and **Harder** go to the stage either side. Then one button, **Start**.

Past runs are a tap away, newest first: the day, the stage and how it felt. Tapping one
changes how it felt, since a run can hurt only the morning after, or removes it.

### During

- **What to do now,** as one word: Warm up, Jog, Walk or Cool down.
- **The time left in it,** in the largest digits the app has.
- **What comes after:** "Then walk, 2½ min".
- **Pause,** which stops the clock and the alerts. **Skip** goes to the next part.
- **Hold to end** finishes early. With no jogging done, nothing is saved.

Each round's plant grows as its jogging gets done.

### After

It finishes by itself when the cool-down is over and is saved right then. One question
follows, **How did it feel?**: Fine, which is what the rules above call manageable, Hard,
or It hurt. Under it is what that means for the next run: "Next time, stage 3". Leaving
it out is fine; the stage then stays.

## The cues

At each change you get an alert: "Jog, 1 min", with two notes going up, or "Walk, 2½ min",
with two going down. The end has three. They are ordinary notifications, set all at once
when the run starts and again after a pause or a skip:

- They arrive with the phone locked, in a pocket, and with the app closed.
- With the phone locked, a paired Apple Watch taps your wrist, as it does for any
  notification.
- The phone's silent switch mutes the notes, and a Focus can hold the alerts back.
- With the app open, only the notes play, with a haptic of its own for each: rising into a
  jog and falling into a walk.

Permission is asked at the first Start, or it was given for the rest alert already. If
it's refused, the screen says that it's silent, and still counts.

## When the app is closed part way

The clock is a time and a position, not something that ticks, so it can't fall behind. It
is kept in the preferences until the run is saved. Opening the app during a run goes back
to it, unless a workout is open. If it ended in the meantime, it's saved as finished at
the time it ended.

## Data

**Migration 7** adds the table `run`: the day, the stage's id with its rounds and seconds
as they were that day, how long was jogged and how long it took, how it felt, and when it
was started, finished and last changed. See [the schema](../SCHEMA.md#run).

A run makes [an automatic copy](automatic-backups.md) due, and so does saying how one
felt.

**In `CoreEngine`,** with no clock, as always. Times come in as seconds:

| Part | Gives |
| --- | --- |
| `RunTimeline` | A stage laid out as parts with their starts and ends |
| `RunClock` | Where in it you are, with pauses and skips, and what was jogged by then |
| `nextRun(after:on:)` | The stage, which run at it this is, and whether to wait a day |

## Done when

- The validator and the app refuse the same broken `walk_run`, and take the sample's.
- Engine tests cover every rule above, a clock paused and skipped in every part, and a
  plan that lost a stage.
- Migration 7 runs on a copy of a version 6 database with its rows unchanged.
- The debug page draws every state, in light and dark mode and with larger text.
- On the iPhone: a whole run with the phone locked in a pocket, every change heard and
  felt on the wrist.

## How these were chosen

**Notifications, not a voice.** A voice over your music says more, but the app would have
to keep an audio session going for half an hour. A notification costs nothing until it
fires and reaches the watch without a watch app.

**On Today every day, not on set weekdays.** The app doesn't know weekdays anywhere else:
lifts go by rotation. A run moved to Sunday is as easy to start.

**Three answers, not a scale.** Each leads to something: up, again, or back. A score from
1 to 10 would need a rule for where one becomes the other.

**No countdown on the Lock Screen yet.** It can show the time left in one part, but only
the app can move it to the next, and the app is asleep then. It would be wrong for most of
the run.

**No distance or pace.** They need the watch or GPS, and GPS sees nothing on a
treadmill. They can come with the Health data.

**Runs stay out of the week on Home.** Counting them would change what a good week means
for the weeks already there. It's a question of its own.
