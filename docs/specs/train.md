# Train tab

Every exercise and how far it has climbed, and every past session. A switch at the
top, drawn like the gym switch, picks **Exercises** or **Sessions**. The app
remembers where you had scrolled to in each until it closes.

What happens after you tap a session is in [v0.1](v0.1.md#past-sessions), and after
you tap an exercise in [Today and history](today-and-history.md).

## Exercises

Two tiles to a row, grouped by workout. A tile shows what you load and how far it has
come: **the plate, dumbbell or pin stands at the top of the steps it has climbed.**

### A tile

- **The name,** top left, on up to three lines.
- **The weight,** drawn as the lift's card draws it: a plate, a dumbbell or a pin
  stack, with the number on it. It follows how the lift was last counted, so a plate
  shows one side and a pin the full number. It is the working weight at the target
  the lift was last done at, which a lighter week doesn't lower.
- **The steps,** on `climbHill`: one for each time the weight went up, or the help
  went down. They lead to a landing at the right, where the weight stands. Four steps
  reach the full height; after that the treads get narrower, and stop at ten.
- **The gain** on the landing, such as "+45 lb", or "25 lb less" on an assist
  machine. Its color is `climbGain`, since `climbInk` isn't readable on the steps.

| The lift | Its tile |
| --- | --- |
| Not done yet | An outline in `track` with no fill, and the plate, dumbbell or pin dotted |
| Done, with nothing gained yet | Level ground, and no gain |
| Eased back below where it began | The same: level ground, never a loss |
| Nothing added to your body | A paw print with the final set's reps or seconds. It climbs a step each time that count went up, and the gain is "+4 reps" |
| Done only in lighter weeks | Level ground, at that week's weight |

Tapping a tile opens the exercise's history at that target.

### The groups

Workouts in rotation order (A, B, C), then the backup gym's workouts, then the plan's
other phases, then **No longer in your plan**. The rotation's groups are open, each
under its medallion and name. The rest are folded into one line with a count, and
open where they are when tapped.

Each exercise appears once, under the first workout that uses it. One that is only
ever a swap appears after the exercise it stands in for, once you've done it. **No
longer in your plan** lists only exercises you've done, latest first.

## Sessions

A trail of islands from the newest session down, winding left and right with dots
between them, on Home's morning sky, or its night in dark mode. The month's name starts
each month.

- **An island per session,** with a plant for each block you trained and a stone for
  each one you skipped, as in the live session. They stand in the workout's order.
- **Beside it:** the date in `ink`, then the workout and the minutes in `skySoft`,
  "Workout B, 54 min", then the gym when it isn't the default. A workout
  [added on a later day](log-anytime.md#for-an-earlier-day) has no minutes.
- **Sets below target,** when there are any, in words: "1 set below target". It is
  bold, in the date's color, because no orange is readable on the blue sky. There is no
  mark on the island, since a stone already means skipped.
- **The cat** sits on the newest island, awake.

Names come from the plan the session was logged under. Tapping a session opens it,
and its back button or a swipe in from the left edge closes it again.

At the foot, **Recently deleted** and a count lead to the deleted sessions, when
there are any.

## Before there's anything to show

- **No plan:** both lists show Today's card for importing one.
- **No sessions yet:** Exercises shows its outlined tiles. Sessions shows one bare
  island with the cat asleep on it, and "Your first workout plants this one."

## Accessibility

- A tile reads as one button: "Leg press, 90 pounds one side, up 45 pounds." An
  island reads "Friday, March 19, Workout B, 54 minutes, 1 set below target."
- The steps, islands, trail and cat are decoration, and are skipped.
- As text grows, tiles grow taller. At the accessibility sizes there is one to a row,
  and the trail runs straight down with the words under each island.
- The count on a paw print is dark in both modes, since white on it is 3 : 1 at best.
- Text on the tiles and on every part of the sky passes 4.5 : 1 in both modes,
  checked by the token tests.

## What it needs

**In `CoreEngine`:**

- `ExerciseHistory` counts the steps of a lift without weight: the times its final
  count went up. The weight, the gain and the other steps are already there.
- `SessionSummary` says which blocks were trained and which were skipped.

**In `DesignTokens`,** as plain functions tested on the PC: `ClimbTile` turns a number
of steps into the staircase and the landing the weight stands on, and `Trail` says
where each island and its dots go.

**Reads:** both lists come from the sessions already read for Today, off the main
thread. The database doesn't change.

**The trail is drawn as it scrolls,** since three sessions a week make about 150
islands a year.

## Not in this slice

- Search, sorting and filters
- A calendar of past sessions
- Charts over all exercises, such as total volume

## Done when

- The engine, token and app tests pass, and CI is green on Linux and macOS.
- Simulator screenshots look right in light and dark mode, with larger text, before
  the first workout, after one, and with a year of sessions.
- On the iPhone 17 Pro, a year of sessions scrolls at 120 Hz.
- The accessibility list holds.

## How these were chosen

Three looks were drawn: a garden, tiles with stairs, and a rack of weights.

**Exercises: stairs and rack together.** The stairs show how far a lift has come, and
the rack shows what to load. Both were wanted, so the weight now stands on its stairs.
The garden showed one workout at a time, with a plant per lift. The rack alone fits
three to a row, so it scrolls less, but it says little about the climb.

**Sessions: the trail,** over a calendar and over a list with a dot for every set. A
calendar shows better how regular the training is, but the trail belongs to the same
world as the live session, and Home's steps already show the week.
