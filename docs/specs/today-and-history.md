# Today and exercise history

The two screens around the live session: Today, which says what to train next,
and one exercise's history, which shows how it has climbed. This is how they
behave. Colors, sizes and motion come from [the design tokens](../design-tokens.md),
and every number either screen shows comes from [the rules engine](rules-engine.md).

Names here follow the sample plan: Workout A, the main gym and the backup gym.

## Today

The second tab, after [Home](home.md). It answers two questions: what is today's
workout, and what do I load?

**Today's workout is one floating island.** It starts as bare soil and grows a plant
for each lift. Finished, it joins the trail of past sessions on [the Train
tab](train.md), drawn smaller there with one plant per superset. Below it is each lift
with its weight for today.

### The scene

Edge to edge behind the status bar, under a sheet that rounds up over it, as on Home.

- **The words,** top left: the day and the plan week ("Wed, Dec 23, week 3", with the
  week type after it when it isn't the default), the workout's name as the headline,
  and one line under it.
- **The sky** follows the clock, exactly as Home's does, over its hills. In dark mode
  it is always the night.
- **The island,** low in the middle, with a place for each lift in the workout's order,
  in two rows. Each lift has the plant it has in the live session.

| On the island | The lift is |
| --- | --- |
| Bare soil | To do |
| A small plant | Under way. It gets taller with each logged set |
| A full plant | Finished |
| A stone | Skipped |

- **The cat** stands on the island's left end, where nothing grows. It waits before a
  workout and while one is open, waves after a break, and sleeps once you're done.

### The sheet

1. **One button,** Home's kind with a second line, always in the same place.
2. **The lifts,** in the workout's order with a thin line between supersets. Each row
   has what you load, drawn as in the live session (a plate, a dumbbell, a pin stack, or
   a paw print for no weight), then the lift's name, its sets and reps, and **today's
   weight**. A lift that goes up today says by how much under its weight, "+5 lb".
   Tapping a row opens the lift's history.
3. **The lighter week,** a quiet switch after the last lift.

Right under the button, unless a session is open, the line **Another workout or day**
leads to [any workout, for any day](log-anytime.md). For a plan that has one, the
[walk-run](walk-run.md) follows as a small island of its own, over the lifts, and then
the [home routine](home-routine.md).

As in the live session, a plate's number is one side and a pin's is the full number.
A lift with no history reads "find a weight". Rows use the live session's words once
a workout is under way: "2 sets left" in bold, "Later", "Skipped today" with the name
struck through. A finished lift lists its sets, and **its drawing turns into its
plant.**

### States

| State | Headline and line | Button | Under it |
| --- | --- | --- | --- |
| Ready | "Workout A", then "Main gym" and "50 min" | **Start Workout A**, "The warm-up first, 4 moves" | Every lift |
| Lighter week | The same, with "Lighter week, 3 left" for the minutes | The same | Fewer sets and lighter weights, and the switch reads "End the lighter week" |
| Session open | "Workout A", "9 of 26 sets done" | **Resume Workout A**, "Dumbbell bench press is next" | Every lift, as far as it is |
| After a break | "Restart the rotation?", "It's been 12 days." | **Start over at Workout A**, and **Carry on with Workout C** | "Your weights pick up from last time either way." No lifts until you answer |
| Done today | "Workout A, done", "52 min, 26 sets" | **See today's session** (quiet) | **Going up next time:** the lifts whose next suggestion adds a step, with the new weight |
| No plan | "Let's get your plan in", over a bare island | The choices for bringing one in | Nothing |

- **The gym:** its name has two small arrows and switches when tapped, as on the whole
  workout's list. With one gym it is plain text. At a gym with a substitute the island
  and the lifts are the substitute's, which still counts as the rotation entry it
  replaces, and "Stands in for Workout A" takes the place of the minutes.
- **After a break** means more than `restart_after_days_off` days since the last
  session, when the first workout isn't next anyway.
- **Failed sets** join the line on a finished day: "52 min, 26 sets, 1 below target".
- **The backup line** stays where it was, under the finished day's button.
- **A workout for an earlier day,** while it's open, has that day in the words over the
  headline: "Tue, Dec 22, week 3".

### Start goes straight to the warm-up

Today already shows the workout, so its Start skips
[the whole-workout list](live-session.md#the-whole-workout) and opens the warm-up, or
the first lift when there's no warm-up. Back opens the list, for a swap or another
first lift. Leaving with no set logged saves nothing. Home's Start still opens the
list, since Home doesn't show the lifts.

### Motion

- **Back from a finished workout,** the plants that are new since you last looked grow
  one after another, front to back, within a second. Then the cat lies down. It
  happens once.
- **Another gym** crossfades the island and the lifts.
- The cat blinks as on Home. Nothing else moves.

With Reduce Motion the plants are simply there. Today adds no haptics.

### What it needs

**In `CoreEngine`:** one function that gives each lift of the next workout, by
superset, with its sets, target, weight for today and change since last time. Today's
card gives only the workout, and Home gives only one lift that goes up. `StepUp` gains
the new weight.

**In `DesignTokens`:** where a whole workout's plants stand on one island, and how tall a
plant is at a share of its sets.

**The database doesn't change.** Everything comes from the read Today already does, and
is worked out when that, the plan or the gym changes, not on every frame.

The preview ribbon and its three sizes go.

### Accessibility

- The scene is one element: "Workout A at Main gym, about 50 minutes, 9 lifts" or
  "Workout A, 9 of 26 sets done". The cat and the plants are skipped. The gym switch is
  a button of its own.
- A row reads "Barbell back squat, 3 sets of 6 to 8, 95 pounds one side, up 5 pounds.
  Opens its history."
- Soil, plant and stone differ by shape, and the rows say the same in words.
- At the accessibility text sizes the island is half as high and a row's weight goes
  under its name.

### Done when

- Every state can be seen on the debug page, in light and dark mode and with larger
  text, and simulator screenshots of them look right.
- The engine's tests cover the lifts in an ordinary and a lighter week, at the backup
  gym, with a kept swap, with no history, and on an assist machine.
- The token tests place 1 to 14 lifts on the island with none behind the cat or off the
  grass, and check the words on every sky at 4.5 : 1.
- Start from Today opens the warm-up, and leaving it with no set logged saves nothing.
- On the iPhone 17 Pro, Today opens as fast as it does now.

## Exercise history

One exercise at one target, because the engine keeps history per exercise and
target. It opens from an exercise's name on Today, from its menu in the live session,
and from the Train tab's list of exercises.

The screen has to read at a glance: you should see the climb before reading a
single number.

From top to bottom:

1. **Header:** back, the exercise's name, how its weight is counted ("Total weight
   at the pin"), and a **target chip** ("10–12 reps") that switches between the
   targets the plan uses it at.
2. **The message:** how far the working weight has climbed at this target, large
   ("+10 lb since Sep 22"), then "4 steps up · next time 227.5 lb".
3. **The staircase chart** (a card):
   - Across: every session at this target, oldest first, evenly spaced. Up: its
     working weight.
   - The line is drawn as stairs. It runs flat while the weight holds and steps up
     between the sessions where it rose, with rounded risers and `accentWash`
     below it.
   - Only three labels: where it started, where it is now, and next time, which
     is a dashed step to a breathing hollow bead.
   - Month marks run along the bottom.
4. **Beads:** one per session, filled by its **final set**. At the bottom of the
   range it is a third full, then two thirds, then full at the top. For any range
   the fill is (final − bottom + 1) ÷ (top − bottom + 1), using the engine's
   bottom and top marks for one-number targets. So each tread fills up, then the
   line climbs.
   - A session with a failed set is an empty ring in `warn`.
   - A lighter-week session is a hollow `track` bead dipped below its tread on a
     dotted stem. It isn't part of the line, since it doesn't count.
5. **Tap a bead:** it does the jelly press, and a small `ink` callout shows the
   date, the weight, every set, and the final set against last time ("final +1",
   "new weight", "failed set" or "lighter week").
6. **Key:** three small icons under the chart (filling beads, failed, lighter week)
   in place of a paragraph.
7. **Recent:** the last three sessions as rows. Each row has the date, a bead per
   set (the final one larger), the weight, and a chip with the final set's change
   on last time (+1, =, −1) or the step taken (+2.5 lb). "All 13" opens the full
   list.

A target never used yet shows an empty state with the mascot at the foot of the
stairs and where its first session will start: the latest weight at any target,
with no step added.

### When there isn't a tidy climb

The mockup shows a lift that climbed for three months. The rest of the time:

- **No climb yet:** the message is the weight itself ("215 lb now"), never a
  loss. After a deload, the stairs show the way down and the message stays
  neutral: "easing back to 197.5 lb".
- **An assist machine:** less help is the climb, so its stairs go up as the
  number goes down, and the message reads "15 lb less help".
- **A bodyweight exercise with nothing added** has no weight to climb. Its stairs
  are one tread, the beads still fill, and the message counts the final set:
  "+3 reps since Sep 22".
- **The same weight next time:** one label says both, "215 now and next".
- **A lift moved between plates and a pin** starts a new climb, since one side and
  the full number don't compare. The page shows the sessions counted the way the
  latest ordinary one was, and its header says which.
- **A target the plan no longer uses** stays in the chip after the plan's own, so
  changing a target never hides the sessions logged at it.
- **An exercise the plan no longer has** keeps its page. The stairs end at its
  last session, with no dashed step, and the message says "no longer in your
  plan" where next time's weight would be.
- **Many sessions:** the whole climb still fits, with no scrolling. Beads and
  lines shrink together, down to 6 pt beads at about a year of weekly sessions.
  The whole column over a bead takes the tap, so small ones stay easy to hit.
- **Few steps:** a short climb sits in the middle of the chart, not along its
  floor.

The callout opens on the latest session. It goes under its bead or over it,
wherever it doesn't cover one of the three labels.

### Why the final set

The last set is where you're most tired, so it is where progress shows first and
the comparison with last time matters most. The engine still moves a weight only
when every set reaches the top; in practice the final set is the last to get
there.

### Accessibility

The chart is one group with a spoken summary ("215 pounds in September up to 225
in December, next time 227.5"). Each bead is a button named with its date, weight
and sets, and the callout is announced when it changes. The bead fill always comes
with a ring, so a partly filled bead never relies on color alone.

## Buttons

Labelled buttons on both screens are medallion buttons with the jelly press; see
Buttons in the design tokens.

"All 13" opens every session at the target as the same rows, newest first.

## How these were chosen

**Today is one island, and what to load.** Its first look, a white card with the
supersets on a ribbon, was drawn before the live session had islands, and next to it
looked like another app. It also listed names without a single weight. Rejected:

- **A trail with an island per superset.** The whole-workout list and the Train tab are
  both trails already, and a third would say nothing new.
- **The old card in new colors.** Quicker, but still a list of names.
- **A plant for every set.** A workout has about 26, too many to read on one island.
- **Tiles with the weight on its stairs.** That is the Train tab's picture, and it shows
  the climb so far, not today.
- **The live session's sunset at any hour.** There the sun times the rest. Here the sky
  matches Home's, so moving between the two tabs doesn't change the time of day.

**The restart question sits inline.** It appears right where Start would be, with
nothing popping up. A sheet shown on opening the app was the other option.

**History took four rounds:**
1. A staircase chart with a number over every dot and a full list. The idea was
   right, but it was too busy.
2. A scrolling chart with a detail card. Too sparse, and scrolling hid the early
   climb.
3. The page itself as a staircase of cards. It took too much reading.
4. The whole climb in one chart, with beads filled by the final set and details
   on tap. You see the progress before you read anything.

**The final set** was picked over the lowest set or every set, for the reason
above.

**History opens from a tap on an exercise and from a Train tab list.** Both were
wanted: tapping is quickest during a workout, and a list finds exercises that
aren't on today's plan.

**Today's extras:** the gym switch and the lighter-week toggle. Body weight and
the last-session note were here first, and moved to Home. The protein tally and
step target from the build plan wait for their phases.
