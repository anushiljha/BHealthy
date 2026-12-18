# Today and exercise history

The two screens around the live session: Today, which says what to train next,
and one exercise's history, which shows how it has climbed. This is how they
behave as wireframed; the high-fidelity pass may refine the look but not the
behavior. Colors, sizes and motion come from [the design tokens](../design-tokens.md),
and every number either screen shows comes from [the rules engine](rules-engine.md).

Names here follow the sample plan: Workout A, the main gym and the backup gym.

## Today

The first tab. One card says what's next, and everything else stays small.

From top to bottom:

1. **Date and title.**
2. **Mascot slot and a two-line note:** the last lift and what's next ("Last lift:
   Workout C, Monday. A is up next."). The slot is empty until the mascot exists.
3. **The workout card** (`surface`, `radius.card`):
   - a `NEXT UP` tag and the plan week, with the week type when it isn't the
     default (`WEEK 1 · EASING IN`);
   - the workout's name, and a line with its supersets and minutes;
   - **the gym switch**, main or backup. At a gym with a substitute, the card
     shows the substitute, which still counts as the rotation entry it replaces;
   - **the preview braid:** the workout's superset medallions on a ribbon, with
     each exercise's name either side. Tapping a name opens its history;
   - **Start**, a main button carrying the workout's letter;
   - **the lighter-week toggle**, which starts a picked lighter week.
4. **Body weight:** one row, logged once a day from here.
5. **Tab bar:** Today, Train, You.

### States

| State | When | The card shows |
| --- | --- | --- |
| Ready | The usual case | As above |
| Lighter week | A lighter week is running | `LIGHTER WEEK · 3 LEFT`, "2 sets each, about 10% lighter", and the toggle reads "End the lighter week" |
| After a break | More than `restart_after_days_off` days since the last session, and the first workout isn't next anyway | "Restart the rotation?", two buttons ("Start over at Workout A" and "Carry on with Workout C") and the line "Your weights pick up from last time either way". No Start until you answer |
| Done today | A session was finished today | The braid drawn complete in `accent`, the session's minutes, sets and failed sets, a "Going up next time" list, and "See today's session" |

"Going up next time" lists the exercises whose next suggestion adds a step, with
the step ("Leg press +2.5 lb"). Each name opens its history.

### What it reads from the engine

The next workout and the restart question; the plan week and its week type; how
many sessions a picked week has left; and, once a session is done, the next
suggestion for each exercise.

## Exercise history

One exercise at one target, because the engine keeps history per exercise and
target. It opens from an exercise's name on Today, from the live session's braid,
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

## Not wireframed yet

- The Train tab's list of exercises and the full session list ("All 13")
- Today before any plan is imported, which needs its own empty state
- Mascot art; both screens have slots only

## How these were chosen

**The restart question sits inline, in the card.** It appears right where Start
would be, with nothing popping up. A sheet shown on opening the app was the other
option.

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

**Today's extras:** the gym switch, body weight, the lighter-week toggle and the
last-session note. The protein tally and step target from the build plan wait
for their phases.
