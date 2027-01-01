# The home routine

A plan can have a short routine for home: a few moves for the core and the back that need
no gym. The app walks you through it one move at a time, times the ones you hold, and
remembers when you last did it. Issue #89.

## In the plan

`routine` is an optional part of [a plan file](program-spec.md#the-home-routine), from
version 1.4 on: a name, about how long it takes, and its moves. A plan without it shows
nothing new anywhere.

## On Today

A small island of its own, under [the walk-run's](walk-run.md#on-today). It's there every
day.

| When | The line under its name |
| --- | --- |
| Not done today | "About 7 min, last done Dec 28" |
| Part way | "Move 3 of 5", and the name reads "Back to Core and back" |
| Done today | "Done, 5 of 5 moves" |

It grows a plant for each move done and a stone for one passed over.

## The routine

It takes the whole screen and looks like the warm-up: the move's name, how much of it, a
cue, and **Done**. **Skip** passes over one move, and **Skip the rest** ends it there. The
sun moves on with every move. Swiping in from the left edge does what the back button does.

**A move you hold gets a timer.** One tap starts it: 5 seconds to get into position, the
hold, and 5 seconds to change over before the next. Two notes going up start a hold, two
going down end it, and three say that was the last, each with its haptic, so nobody has to
look at the phone. They are [the run's notes](walk-run.md#the-cues), and the silent switch
mutes them. **Done without it** is there for a hold you counted yourself.

After the last move it's saved and says so. Opening it again that day offers to do it
again, or to remove it.

- With no move done, nothing is saved.
- One left part way goes on where it was, that day. Opened on a later day, what was done
  of it counts for the day it was done, and a new one starts.
- It doesn't count as a lift, so Home's week, the garden and the rotation leave it out.

## Data

**Migration 8** adds the table `routine`: the day, how many moves it had, how many were
done, and when. See [the schema](../SCHEMA.md#routine). One makes
[an automatic copy](automatic-backups.md) due.

**In `CoreEngine`:** `Routine` and its moves, `Hold`, which says where a timer is after
so many seconds, and `RoutineRun`, which moves are behind you.

## Done when

- The validator and the app refuse the same broken `routine`, and take the sample's.
- Engine tests cover a hold's timer at every change, and a routine done, skipped and ended.
- Migration 8 runs on a copy of a version 7 database with its rows unchanged.
- The debug page draws every state, in light and dark mode and with larger text.
- On the iPhone: a whole routine, with a hold timed without looking.

## How these were chosen

**A checklist of its own, not a workout.** As a workout it would ask for weights and reps,
take a turn in the rotation and count toward the week. Nothing in it is worth logging set
by set.

**Only how many moves, not which.** Nothing compares them, and a new plan can rename them.

**No levels yet.** Core moves get harder every few weeks. For now that's a new version of
the plan; the app could offer the next level once there's a log to go by.

**The timer starts with a tap, not by itself.** You choose when you're down on the floor.
