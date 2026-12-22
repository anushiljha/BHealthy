# Live session

The screen you use between sets: it shows the whole workout as one ribbon (the
braid), opens the current set for logging, and times the rest. This is the
high-fidelity version of the layout locked in the mockups; v0.1 builds it as
written. Colors, sizes, type and motion come from [the design tokens](../design-tokens.md),
and every suggestion, target and rest window comes from [the rules engine](rules-engine.md)
and [the program spec](program-spec.md).

Names here follow the sample plan: Workout A opens with superset A, a barbell
back squat (A1) and a lat pulldown (A2).

## Layout

From top to bottom:

1. **Header:** a round back button, the workout's name with the plan week and
   gym under it, the warm-up ring (sets of the warm-up checklist done, such as
   5/7), and **Finish**, which saves the session after a 1.2 s press and hold.
2. **The braid**, which scrolls: the workout's supersets in order, each a
   medallion with its exercises named either side, and between them one row per
   set, alternating sides the way a superset alternates. The ribbon is `accent`
   up to the current set and `track` after it.
3. **The open band** (`surface`, full width): the current set, opened in place on
   the braid. Only one set is open at a time.
4. **The bottom bar**, fixed: the rest bar and mascot while resting, and the main
   button. The braid fades out under it.

## Set islands

Each set on the braid is a small island sitting on the ribbon, with its numbers
beside it. The island is drawn, not decorated: its size and color say what
happened, so the braid reads as a map of the session before any number is read.

| Set | Island | Beside it |
| --- | --- | --- |
| Logged | `island` top over an `islandCliff` side, with a small drip below, like a floating island | `weight × reps`, then `RIR n · result` |
| Beat last time: not failed, and heavier than last time's same set (less help on an assist machine), or as heavy for more reps | As logged, plus a small `accent` flag | The result in `accentText`, such as `+1` |
| Failed | `islandWarn` top over an `islandWarnCliff` side | Numbers and result in `warn`, such as `below 8` |
| With drops | As logged, with one islet per drop trailing toward the ribbon | A third line: `↳ 160×7 · 140×6` |
| Not done yet | A dashed `tickMajor` outline filled with `page` | Last time's numbers in `inkSoft`, and `last time` |
| Up next, once rest allows | A dashed `accent` outline with the `breathe` pulse | `up next` in `accentText` |

**Size follows the work done.** The island's area is proportional to the set's
volume (weight × reps) compared with last time's final set of the same exercise:
width = 42 pt × √(volume ÷ last volume), kept between 30 and 50 pt. Area, not
width, carries the number, because the eye judges a shape by its area; the
square root keeps a set twice as heavy from looking four times as big. An islet's
width is 55% of what its drop's own volume gives, at least 12 pt.

**Shapes stay put.** Each outline is a smooth closed curve through eight points
around an ellipse, each point nudged by a pseudo-random amount seeded from the
session and the set's position. The same set always draws the same island, on
every screen and after every relaunch.

A newly logged set's island rises into place (`islandRise`). Tapping any island,
or the 44 pt area around it, opens that set's band. A slot's sets are logged in
order, so tapping a set further on opens that slot's next one.

A superset alternates sides by exercise; an exercise on its own alternates by set.

## The open band

### Editing a set

- The exercise's tag and name (`A1 · Barbell back squat`) and `SET 3 OF 3`.
- The slot's cue from the plan, in `inkSoft`.
- **Weight × reps**, large. Tapping one selects it; tapping the selected one
  again opens the keyboard with the whole number selected, so typing replaces
  it. While typing, a bar on the keyboard with **Done** takes the bottom bar's
  place; Done, picking another number or logging the set all keep what was
  typed. The weight step pill (`±2.5`) sits beside the
  weight and cycles 5, 2.5, 1 and 0.5 lb for this exercise at this gym.
- **The ruler** under them: a fixed marker over a sliding scale, for whichever
  number is selected. It marks last time's value and, for reps, the target range.
- `Last time 185 × 8` and the result so far: `+5 lb on last time`,
  `Ties last time`, `Top of range · add weight next time`, or
  `Below 8 · failed set` in `warn`.
- **Add drop**, only where the exercise allows drop sets. A drop opens at last
  time's same drop, else about 20% lighter (at least one step, more help on an
  assist machine) with the set's count. Each drop's weight and reps are set the
  same way, and a drop can be removed.

A set opens at the weight the rules engine gives (the suggestion for the first
set, then the set before) and at last time's count for the same set, else the
count of the set before, else the bottom of the target. An exercise done for the
first time opens at 0 with "First time: work up to a weight that fits".
### After logging

The band keeps the exercise's tag and name, then `Set 3 logged · 185 × 9 ·` and
the result, and asks "Reps left in the tank?" with four chips: 0, 1, 2, 3+.
Picking one is optional and can be changed until the session is saved; picking
the same chip again clears it. Tapping the logged line opens the numbers again
to fix them, with **Save set 3** on the main button and **Remove this set** for a
set logged by mistake; the slot's later sets move up a number.

## The main button

A main button from the button tokens: `ink` fill, a medallion at its leading
edge showing the exercise's tag, and an icon at the end. It squashes on press
(`jellyPress`), wobbles back (`jellyRelease`) and sweeps its ring (`ringSweep`).

| When | Medallion | Label | Icon | Does |
| --- | --- | --- | --- | --- |
| A set is open | `A1` | `Log set 3 · Back squat` | Check | Logs the set, starts the rest |
| The set is logged, its partner isn't | `A2` | `Next · A2 Lat pulldown` | Arrow | Opens A2's next set and scrolls to it |
| Both sets of the round are logged | `B` | `On to superset B` | Arrow | Opens the next superset's first set |
| Every set is logged | Check | `Hold to finish` | None | Saves the session after the same 1.2 s hold as Finish |

Labels use the exercise's name and never wrap; a long name ends in an ellipsis.
Plans have no short names yet. Skipping rest and adding time stay on the rest bar, so the main button
always means "the next thing in the workout".

## Rest

Logging a set starts the rest window the plan gives for that slot. The rest bar
rises out of the main button (`emerge`) and shows a draining ring with the next
exercise's tag, the countdown, a caption, **+15 s** and **Skip**:

| Phase | When | Bar | Caption |
| --- | --- | --- | --- |
| Resting | Before the window's lower end | `surface`, `inkSoft` ring | `Rest · then A2 Lat pulldown` |
| OK to go | Between the lower and upper ends | `accent` ring | `OK to go · A2 Lat pulldown` |
| Go | Past the upper end; the timer counts up | `accent` fill, `inkOnFill` text, `celebrate` pop | `Go · A2 Lat pulldown` |

The countdown reaches zero at the upper end of the window. **+15 s** moves both
ends of the window. Skip, or logging the next set, sinks the bar back into the
main button (`sink`, `squashGulp`). The next set's island starts to breathe
"up next" once the rest reaches the window's lower end.

### The mascot during rest

Above the rest bar, the mascot stands beside a speech bubble (`surface`,
`radius.field`, `lift`) that coaches the next exercise:

- while resting and once it's OK to go, the bubble shows the next slot's cue;
- once rest is over, it shows last time's numbers: "Your turn. Last time 120 × 10."

The mascot acts out the next exercise's movement in a slow loop (`mascotDemo`)
and holds still with Reduce Motion on. **v0.1 ships the bubble with an empty
mascot slot**, because the final mascot isn't drawn yet. Picking a
movement needs a movement pattern per exercise (pull, press, squat, hinge and so
on), which the program spec gains when the mascot arrives.

## What it reads and writes

Reads, through the rules engine: the session's slots in order, each slot's
target, rest window, cue and drop-set rule, the suggested weight and reps, last
time's numbers, and whether a count is a failed set. Writes: each set's weight,
reps, optional RIR and drops, as it is logged, so a closed app loses nothing.
Finish saves the session.

## Accessibility

- Every island is a button whose label reads the set: "A1 set 2, 185 × 7, RIR 0,
  below 8, drops 160 × 7 and 140 × 6".
- Weight and reps are adjustable with VoiceOver's swipe up and down, one step at
  a time, as the ruler is.
- With Reduce Motion: the ribbon and islands appear whole, the rest bar
  crossfades, and the mascot holds a still pose. The rest ring still drains,
  because it is information.
- Text scales with Dynamic Type; at the largest sizes the set numbers move
  under the island instead of beside it.
- The screen stays awake during a session.

## Later

Parked, not in v0.1:

- **Exercise demonstrations:** a short animation of each exercise with posture
  tips, opened from the band's title.
- **A mascot that shows each exercise more exactly**, beyond a pose per movement
  pattern.
