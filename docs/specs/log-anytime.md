# Log any time

The log follows what you did, in whatever order you did it. The app suggests the next
workout, and you can always log another one, for another day, or a second one. Body
weight works the same way.

Before this, a workout done while the phone was out of reach had no way in, doing C
after A lost B, and a day held one workout and one weigh-in.

## A workout out of turn

**Another workout or day** is a quiet line under Today's button, whenever no session is
open. It opens a sheet:

1. **The last four weeks as a row of days,** today at the right and picked to start
   with. A dot marks a day that has a workout.
2. **The rotation's workouts,** each with its letter and when you last did it: "Next,
   last done Monday", "Last done today", "Not done yet". The one that's next is the
   main button. For an earlier day they read as things stood then: "Not done by then".

Picking one opens [the whole-workout list](live-session.md#the-whole-workout), since
Today didn't show its lifts. Nothing is saved until you start it. A day holds as many
workouts as you log.

At a gym with a substitute, the sheet offers the substitute under the rotation entry
it stands in for, as everywhere else.

### For an earlier day

You're typing in something that's already over, so the live session drops its clock:

- The list's header has the day ("Tue, Dec 22") in place of the minutes.
- No warm-up, no lighter sets, no rests, no rest alert and nothing on the Lock Screen.
- Its weights are what that day would have suggested: only workouts from up to then
  count.
- Its gym can be switched on the list, for that workout only. Today's gym stays.
- It has no length afterwards. The Train tab reads "Workout B" where another reads
  "Workout B, 54 min", since the time it took to type says nothing.

It can be left part way and resumed like any session. One you leave open is finished
the day after you started typing it in, as [any open session is](v0.1.md#live-session-more-rules),
on the day it's for.

## What's next

**The next workout is the one you've gone longest without.** Done in order, that is
the rotation as it always was. Out of order, the one you jumped over comes back:

| Done | Next |
| --- | --- |
| A | B |
| A, C | B |
| A, C, B | A |
| A, B, B | C |

It goes by the day a workout is for, not by when it was typed in: with A and C done today
and B then added for yesterday, B is next again, since yesterday is the longest ago.
Workouts never done in this phase come first, starting after the last one done: with only
B done, C is next, then A. The full rules are in
[the rules engine](rules-engine.md#the-next-workout).

## Weigh-ins

**Log** on Home's tile opens the same ruler with the row of days above it. Every save is
a new entry, for the day that's picked. Under the button are that day's weigh-ins with
their times, each with a button that removes it; one typed in on another day reads
"added later" instead of a time.

**The day's first weigh-in is the one that counts** toward the 7-day average, the line
and the goal's path. You weigh less after a workout, by the water you sweated out, so
the average would move with when you stepped on the scale, not with you. The others
stay in the log and in backups. The sheet says so once a day has two.

## Data

**Migration 6:**

- `body_weight` gets an `id`, so a day can hold several. Every entry is carried over.
- `session.added_later`, 1 for a workout logged on a later day than its own.

**In `CoreEngine`,** with no clock, as always:

| Function | Gives |
| --- | --- |
| `workoutChoices(on:_:)` | Each workout of the rotation as it would start that day, when it was last done, and which is next |
| `upNext(_:on:_:)` | One of them, picked by hand |
| `daily(_:)` | The weigh-in that counts, for each day |

An open session is settled by when it was started, not by the day it's for. Otherwise
one added for yesterday would be finished under your thumbs.

## Done when

- Engine tests cover the table above, a phase's first workouts, a long break, a
  substitute gym, an entry gone from the plan, an earlier day's history, and a day with
  several weigh-ins.
- Migration 6 runs on a copy of a version 5 database with its rows unchanged.
- A simulator walk-through logs A and then C on one day, adds B for the day before,
  leaves it, resumes it, and finds it on the Train tab without minutes. A second adds a
  workout at the other gym and finds today's gym unchanged. A third logs two weigh-ins
  on one day and one for the day before, and removes one.
- On the iPhone, a workout added for yesterday takes no longer than reading it out.

## How these were chosen

**The longest without, not the one after the last.** After A and then C, the old rule
said A, and B waited another round. Going back to B is what a rotation is for: every
muscle gets its turn. Counting workouts done this week was the other option; it would
need a week to belong to, and the rotation follows sessions, not days.

**The day's first weigh-in, not the last or their mean.** The first is the one most
often taken in the same state. The mean of a day would mix before and after a workout.
Asking you to mark the one that counts is a question for every weigh-in.

**A line under the button, not a row of A, B and C on Today.** Most days you do what's
next, and Today says one thing. Three choices up front would ask every day.

**Finished workouts can't be opened again to add lifts to them.** A lift that isn't in
the plan's workout waits for its own slice; so does moving a workout to another day.
Deleting it and adding it again does that today.
