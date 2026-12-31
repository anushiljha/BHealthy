# Home

The first tab, and where the app opens. One illustrated scene shows how the week
is going, one button starts the next workout, and three short sections below say
how the training is going. Today keeps the workout itself.

Home is meant to raise the right feeling at the right moment: hope on a Monday,
pride when the week is made, welcome after a break. It works the moment out from
the log and the clock, and never asks for a mood.

Colors, sizes and motion come from [the design tokens](../design-tokens.md), and
every number comes from [the rules engine](rules-engine.md). Names here follow
the sample plan.

## The week

Home counts **calendar weeks, Monday to Sunday**, in your time zone. The plan's
own weeks still count from the first session (see
[the rules engine](rules-engine.md#plan-weeks)); they set sets and effort, and
Home doesn't show them.

- **A lift** is a finished session with at least one logged set. A session at the
  backup gym and a lighter one count the same as any other. A deleted one
  doesn't count.
- **The weekly target** has two marks: `floor`, which makes a **good week**, and
  `full`, which makes a **full week**. The sample plan uses 2 and 3.

### In the plan file

Version 1.1 of the [program spec](program-spec.md) adds one optional field:

```json
"weekly_target": { "floor": 2, "full": 3 }
```

Both are whole numbers from 1 to 6, and `floor` can't be above `full`. A plan
without the field, which includes every 1.0 file, gets a `full` of one pass
through the phase's rotation, up to 6, and a `floor` one below it, never under 1.

### Weeks steady

The number of good weeks in a row, ending last week, or this week once it is
good. It shows from 2 up.

- A missed week, one below the floor, hides the count. It never reads 0, and
  nothing says it was lost.
- **A full week straight after a missed one brings it back.** The missed week
  isn't counted, and the run carries on: good, good, missed, full reads 3. Two
  missed weeks in a row, or a week after a missed one that is only good, start a
  new run.
- The first session's week can start a run but never breaks one, since it may
  have begun on a Saturday.

### The garden

Everything earned, drawn as flowers on the steps:

- one flower for each good week, ever;
- one **gold flower** for each comeback: the first session after a break longer
  than the plan's `restart_after_days_off`.

Tap one and [it says which week it was](easter-eggs.md#asking-a-flower).

The garden never shrinks for a missed week. It holds nine flowers; past that,
every ten become a tree on the hills behind, so a year is a small wood. It is
worked out from the history each time, so there is nothing to store or repair.

## The screen

From top to bottom:

1. **The scene**, edge to edge behind the status bar:
   - **The words:** a greeting, a headline of up to two lines, and one supporting
     line. They come from the moment, below.
   - **The sky** follows the clock (see The sky).
   - **The steps:** the ground, then one grassy step per lift up to a full week.
     Reached steps are bright and carry the workout's medallion and weekday; the
     rest are pale. Flags mark the good week and the full week, and turn `flag`
     coral when reached. With more than three steps, only the two marked ones
     are labelled.
   - **The cat** stands on the step reached, or on the ground. She can be petted, and wears
     [a laurel](easter-eggs.md#a-laurel-for-a-real-first) in the week of a real first.
   - **The garden**, with "6 weeks steady" on the ground beneath it.
2. **One button**, on a sheet that rounds up over the scene. It is Today's main
   button with a second line: "Start Workout A" and "Main gym, about 55 min". It
   opens the live session at today's gym, on the whole-workout list.
3. **Going up:** up to two lifts that have climbed.
4. **Could use a nudge:** one lift that has stalled.
5. **Body weight.**

A section with nothing to show is left out, title included. Each section has one
color: green for climbing, apricot for the nudge, blue for body weight.

### The button

| When | It reads | It does |
| --- | --- | --- |
| Usually | Start Workout A | Opens the live session |
| A session is open | Resume Workout A, with "5 of 14 sets logged" | Reopens it |
| The restart question is waiting | Ease back in, with "Start over at A, or carry on with C" | Opens Today, where the question is |
| Finished today | Workout A, done, with "52 min, 26 sets" (quiet) | Opens Today |
| Rest day | Workout B is next, with "Whenever you're ready" (quiet) | Opens Today |
| No plan | Import your plan, with **Try the sample plan** and **Restore a backup** under it | As on Today |

Quiet means the secondary style: Home never presses for a workout on a day off.

**Make it a lighter one** sits under Start after a hard session and after a
break. It lightens the next workout only: a lighter week picked with one session
left, so the engine's rules for lighter weeks apply unchanged and the session
doesn't move any progression. Tapping it again undoes it. It is left out when the
plan has no lighter week, or when one is already running.

### Going up

The two lifts that have climbed the most steps in the last 8 weeks. A climb is
the working weight now, less the working weight at the first ordinary session in
that window, at the same target; it is divided by the lift's step, so a leg press
doesn't always outrank a curl. Ties go to the lift done last. On an assist
machine, less help is the climb.

Each tile has the name, the change ("+7.5 lb"), "since Nov 2", and the history
screen's staircase with a flag on today's step. Tapping it opens that lift's
history at the target it was last done at. A single lift takes the full width.

### Could use a nudge

One lift whose last two ordinary sessions at the same target had the same working
weight and no more reps in total, and which isn't due to go up. The longest stall
comes first. The cat peeks over the tile's edge, and the words give the fix: "65
lb twice now. Try one more rep before adding weight."

Only lifts done in the last 8 weeks count, so one the plan dropped long ago isn't
brought up. When the plan's deload is due next time, the words say that instead:
"65 lb twice now. Next time it eases to 57.5 lb, to build back up."

### Body weight

Moved here from Today. The tile shows the average of the last 7 days' entries, a
line of that average over 8 weeks, and **Log**, which opens the
[weigh-in sheet](log-anytime.md#weigh-ins). On a day with several entries, its first
counts. With no entry in 7 days it shows the last one and its date.

A **goal weight** can be typed on the You tab. It appears as a flag with its
number at the end of a dotted path, and nothing more: no pounds to go, no date,
no color for up or down. The cat never reacts to body weight.

**Pounds or kilograms.** A switch beside the goal weight on the You tab, lb or kg.
The tile, the Log sheet and the goal then read and take that unit, in steps of 0.1.
Entries stay stored in pounds, so switching changes no history and no backup. The
choice is one more column in `settings`, `body_weight_unit`, set to `lb` until you
change it. Lifts are always in pounds.

A weight entered in kilograms is stored as its exact pounds, not rounded, so it
reads back as the tenth you entered. Saving a weight or a goal without changing
its number keeps the pounds it had: 180.5 lb reads as 81.9 kg, and turning that
back would give 180.6. A goal still being typed when you switch is saved in the
old unit first.

## Moments

The first row that fits is the one shown.

| # | Moment | When | Raises | Headline and line | Cat |
| --- | --- | --- | --- | --- | --- |
| 1 | Session open | A session isn't finished | Calm | "Right where you left off." "5 of 14 sets logged." | Idle |
| 2 | No plan | Nothing imported | Curiosity | "Let's get your plan in." "BHealthy trains from your own plan file." | Waving |
| 3 | First day | A plan and no session | Already started | "Ready when you are." "Today just finds your starting weights." The ground reads "Plan's in" | Idle |
| 4 | First one back | Finished today, after a break | Relief, then pride | "First one back is the hard one." "You did it. That one's gold." | Cheering |
| 5 | Week made | Finished today, and it reached the floor | Pride | "That makes your week." "Enjoy it. B can wait." | Cheering |
| 6 | Full week | Finished today, and it reached full | Pride, quieter | "A full week." "That's every step." | Cheering |
| 7 | Done today | Any other session finished today | Satisfaction | "That's a step up." "One more lift makes your week." | Idle |
| 8 | Back after a break | More than `restart_after_days_off` days since the last session | Welcome | "Good to see you again." "Your garden kept. Today plants a gold one." | Waving |
| 9 | Rest day | A session yesterday | Ease | "Rest day. You earned it." "Resting is part of the plan." | Asleep |
| 10 | After a hard session | The last session failed sets on two or more exercises | Understood | "Monday was a hard one." "Everyone has those. Lighter still counts." | Umbrella |
| 11 | New week | Monday, no lift yet | Hope | "New week, fresh steps." "Two lifts make it a good one." | Idle |
| 12 | Out of reach | The floor needs more lifts than there are days left | Permission | "A lift today still counts." "Weeks don't have to be perfect." | Idle |
| 13 | Nearly there | One lift short of the floor | Momentum | "One more lift makes your week." | Idle |
| 14 | Good week, going on | At the floor, short of full | Pride, with choice | "Good week, done." "One more makes it a full one, if you like." | Idle |
| 15 | Full week, going on | At full or past it | Ease | "Full week, done." "Anything more is extra." | Idle |
| 16 | Any other day | Nothing above | Hope | "Two lifts make a good week." | Idle |

- Moment 8 has its own day count because the engine's restart question stays
  silent when the first workout is next anyway. The break is still a break.
- Counts in the words are worked out, never fixed: "Two more lifts make your
  week", "One more makes it a full one", and nothing about more once the week is
  full. With no flower yet, moment 8's line is just "Today plants a gold one."
- Moment 10 names the weekday for a session in the last six days, else it reads
  "Last time was a hard one."
- Where a moment has no line of its own, and in moments 11 and 14, the line can
  carry news instead: first the repair offer ("A full week brings back your 6"),
  then a lift that goes up today ("Leg press goes up to 227.5 lb today").
- On the day of a real first, the line gives it to the lift whatever the moment:
  "Barbell back squat: your first 45 a side."
- Nothing is offered that the days left can't hold: no "one more" on a Sunday
  evening after that day's lift, and no repair offer once a full week won't fit.

### Rules for the words

Say what happened, stay kind, offer one next step, and leave the choice open.

- "If you like" and "whenever you're ready", never "you should" or "don't forget".
- A missed day or week is never counted, dated or mentioned.
- Praise names the thing done, and the sunburst shows at most once a week, so it
  keeps its meaning.
- No exclamation marks, no emoji, and dry humor only about wins.

### The greeting

"Morning" from 5:00, "Afternoon" from 12:00, "Evening" from 17:00 and "Late one"
from 21:00, followed by your name when there is one: "Evening, Sam". The name is
typed once on the You tab, stays in the app's database, and can be left empty.

### The sky

| Sky | When |
| --- | --- |
| Morning | 5:00 to 16:59 |
| Sunset | 17:00 to 20:59 |
| Night | 21:00 to 4:59 |
| Rain | Moment 10, whatever the time |
| Sunburst | Moment 5, whatever the time |

Fixed hours, because the real sunset would need your location. In dark mode every
sky has a dark version (the clock's three share the night), so opening Home at
night never lights up the room.

## The cat

The poses are idle, cheering, waving, umbrella, asleep, peeking and, for petting, on
her back. Each is a
flat vector in the app's asset catalog, in a body layer and an eyes layer, behind
one `Mascot` view that takes a pose. Swapping the drawings later touches no
screen.

It is a ginger tabby with a white muzzle, bib and mitts, a cream tip to its tail,
green eyes and one ear clipped straight across. The clipped ear and the green eyes
are what make it this cat and no other, so every pose keeps them. The artwork stays
all rights reserved, as the README says for all mascot art.

## Launch

On a cold start the icon opens into the app, and its circle turns out to be the
cat's eye. Coming back to an app still in memory shows none of this, so it never
plays between sets.

| Seconds | What happens |
| --- | --- |
| Before 0 | iOS shows the launch screen: the icon's green with its circle, in dark mode too. The app's first frame is the same picture, and holds until Home has loaded underneath |
| 0 to 0.44 | The B squeezes into a slit and the ring closes round it: an eye |
| 0.34 to 0.8 | The green opens from the eye outward, onto Home. The cat is right up against the glass; it moves back until its whole face shows, and its pupils widen |
| 0.82 to 0.98 | It blinks |
| 1.02 to 1.48 | It hops back to its step, and lands with a small squash |

- **It is the day's own cat.** The launch draws the pose Home is about to show. On
  a rest day the cat opens its eyes, sees it's you, blinks and is asleep again; in
  the rain it brings the umbrella; after a good week it lands cheering.
- **It ends as Home.** The last frame is Home's cat, on its step at its size, so
  nothing fades or jumps. Its wave and its blinks start from there.
- **A tap skips it**, with a short crossfade.
- **With Reduce Motion** the mark holds for 0.28 s, then crossfades into Home.
- **It never holds Home up.** Home loads underneath, and VoiceOver reads it from
  the start. If there is no cat to go to within 2 s, because the database didn't
  open, the mark fades and shows what's there.

- **The greens may differ a touch.** In the simulator iOS draws the launch screen a
  little brighter than the color it's given, in sRGB and Display P3 alike, and
  fades between the two over 0.2 s. Nothing here corrects it, since a phone may not
  do the same.
- **A busy phone pauses it, never skips it.** Its clock counts the time it has been
  on screen, at most 0.05 s a frame, and the cat is drawn behind the green while the
  mark still holds, so the slow first drawing isn't seen.

Every frame is worked out from the time alone, by `LaunchSequence` in
`DesignTokens`. The tests check that the first frame is the launch screen, that the
eye is exactly where the mark was, and that the last frame is Home's cat.

### Why this one

- **Drawing the cat as shapes in every frame** would be sharp at any size, but it
  means keeping every pose twice. The launch scales one picture instead, drawn at
  the size it has while the face holds still.
- **A film or a Rive file** couldn't land on a step that moves with the week, and
  Rive would be a second dependency.
- **A longer hold on the mark** was the first idea (about a second). iOS already
  shows the launch screen while the app loads, so holding it again only adds
  waiting.

## Motion

Home holds still, so the few things that move mean something:

- on a cold start, [the launch](#launch);
- the cat blinks about every 7 s, and waves twice in moments 2 and 8;
- coming back from a finished workout, the cat hops up to its new step once
  (0.6 s), the step brightens, and a new flower opens;
- buttons keep the jelly press.

Nothing else moves: no drifting clouds, falling rain or turning rays. With Reduce
Motion the cat doesn't blink, wave or hop, and the new step crossfades.

The hop comes with the milestone haptic in moments 4 to 6 and on the day of a real first,
once.

## What changes elsewhere

- **Tabs:** Home, Today, Train, You. The app opens on Home. Home's icon is
  Phosphor's house.
- **Today** loses its body-weight row. For a single lighter workout it says "Lighter
  workout" where a lighter week says how many are left.
- **You** gains a card with two optional fields, your name and your goal weight,
  and the lb and kg switch beside the goal.
- **Finish** returns to the tab the session was started from.

## Data

**Migration 2** adds two columns to `settings`, both empty to start: `your_name`
(text, 40 characters at most) and `goal_weight` (pounds, above 0). Everything else
on Home is worked out from what is already stored. **Migration 5** adds
`body_weight_unit`, `lb` or `kg`. An older backup is brought forward on restore, as
always.

**In `CoreEngine`,** as pure functions with no clock:

| Function | Gives |
| --- | --- |
| `Day.startOfWeek` | The Monday of a day's week |
| `weekSoFar(history:today:target:)` | Lifts this week, the days left, and whether the floor or full is reached |
| `steadyWeeks(history:today:target:)` | The count, and the count a full week would bring back |
| `garden(history:target:)` | Good weeks and comebacks, ever, each with its date |
| `laurel(history:today:)` | A real first from this week, for the cat to wear |
| `homeMoment(_:)` | The moment, from the same inputs as Today's card |
| `climbs(history:today:)` and `stall(history:today:)` | The two sections' lifts, over sessions that counted the weight the same way |
| `nextRise(in:week:history:)` | The lift that goes up today, for the news |
| `lighterOne(for:pick:history:)` | Whether "Make it a lighter one" shows, and is on |
| `bodyWeight(_:today:)` | The 7-day average and its line |

The app turns those into words, and picks the greeting and the sky from the
clock. Home loads in one read, off the main thread.

## Accessibility

- The scene is one element that reads as a sentence: "This week: one lift, Workout
  C on Monday. One more makes a good week. 6 weeks steady." The cat is
  decoration, and is skipped.
- The headline and lines scale with Dynamic Type and push the steps down; at the
  accessibility sizes the steps shrink to half height.
- Every reached step has a medallion, and every flag a label, so nothing relies on
  green or coral alone.
- Text on each sky, and on each tile, passes 4.5 : 1 in both modes, checked by the
  token tests.

## New tokens

Added to the design tokens with the build: a `display` type size (30 / 33, Funnel
Display heavy) for the headline; the five skies and their dark versions; the
steps, reached and waiting; `flag`; the flower colors; and the three section
colors. The scene is 440 pt high under a sheet with a 32 pt corner.

## Not in this slice

- **Suggesting a whole lighter week** (question 166). "Make it a lighter one"
  covers the same need for one workout; the trigger for a full week needs a rule
  the engine doesn't have yet.
- **The backup reminder** stays on Today's done card.
- **Phase changes and new bests** as news on the supporting line.
- Notifications of any kind.

## Done when

- Every moment in the table can be seen on a debug page, in both modes.
- The engine's tests cover: weeks across a year's end and a clock change; a
  session on a Sunday and the Monday after; every order of good, missed and full
  weeks up to four; a comeback on exactly the plan's days off and one more; each
  moment, and each pair where the higher one must win; and a plan with no weekly
  target.
- A 1.0 plan file still imports, and the sample plan carries the new field.
- Migration 2 runs on a copy of a version 1 database with its rows unchanged, and
  migration 5 on a copy of a version 4 one.
- Switching between lb and kg any number of times changes no stored weight.
- Home reaches the screen as fast as Today does now, checked in Instruments.

## How these were chosen

**Steps for the week, not a row of days.** Both were drawn. The steps show how
close the goal is before you read anything, and they match the history screen's
staircase. A day row says which days, which matters less.

**One scene, then separate sections.** The first version put the button, the
lifts and body weight at the same volume on one page, and it read as a mix. Now
one picture answers one question, and each section below has its own title and
color.

**The moments follow evidence where there is some.** None of it was gathered on
this app, so it guides the design and proves nothing about it:

- In a study of 61,293 gym members, a small bonus for returning after a missed
  workout did best of 54 programs, about 27% more visits than the control
  ([Milkman et al., 2021](https://doi.org/10.1038/s41586-021-04128-4)). The bonus
  was money, and the authors expect the top estimates to be inflated. It is why a
  comeback earns something nothing else does.
- Showing an unbroken streak raises later effort compared with showing a broken
  one, and being able to repair it softens the harm
  ([Silverman and Barasch, 2023](https://doi.org/10.1093/jcr/ucac029)). It is why
  a broken count disappears, and why a full week restores it.
- People led to treat themselves kindly after failing a test studied longer for
  the next ([Breines and Chen, 2012](https://pubmed.ncbi.nlm.nih.gov/22645164/)).
- Negative posts about five fitness apps described shame, and disappointment at
  slow progress toward a target
  ([UCL, 2025](https://www.ucl.ac.uk/news/2025/oct/emotional-strain-fitness-and-calorie-counting-apps-revealed)).
  It is why body weight shows a goal but never a distance.
- Most interface animation should last 100 to 500 ms, and be subtler the more
  often it is seen
  ([Nielsen Norman Group](https://www.nngroup.com/articles/animation-duration/)).

**A garden as well as a count.** A streak alone is all or nothing. The garden is
a total, so a missed week costs the count and leaves everything else standing.

**No mood question.** Asking how you feel was considered. It adds a step before
every workout, and the log already says when a session was hard or a while ago.

**Start opens the workout, not Today.** Opening Today first was the other option; it
adds a screen before the thing done most. What to load and the
lighter week stay on Today; the gym can be switched there and on the workout's
list.

**Rejected:** activity rings, a day streak, points and levels, a month calendar,
quotes, reminders that play on guilt, and rain on the day of the hard session
itself, when finishing it is what counts.
