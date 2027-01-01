# Live session

The screens you use at the gym. First the whole workout as a list, then one lift
at a time: its island, the weight drawn as the thing you load, and one button
that logs the set. All of it is built.

Three questions have to be answered at a glance, from a bench, out of breath:
which lift am I on, what did I just do, and is this lift finished?

Colors, type, motion and haptics come from [the design tokens](../design-tokens.md),
and every suggestion, target and rest window from [the rules engine](rules-engine.md)
and [the program spec](program-spec.md). Names here follow the sample plan:
Workout A opens with a barbell back squat paired with a lat pulldown.

## One drawing, one fact

Nothing on the screen is only decoration.

| Drawing | Says |
| --- | --- |
| The big island | The lift you're on. One plant per logged set, bare soil for each set to go, a stone for a skipped one |
| The cat | Where you are. It naps while you rest |
| Small islands in the sky | The next lift, and one left half done or put off |
| The sun | The rest left |
| A plate, a dumbbell or a pin stack | What the weight number counts |
| Paw prints | Reps, filled up to the count, in rows of five |
| Dots along the top | Every lift in the workout, grouped in pairs |

## The whole workout

**Start** on Home opens this list, so you see the session before you're in it.
[Today](today-and-history.md#today) shows the lifts itself, so Start there goes straight
to the warm-up. **Resume** goes to the lift you were on. The list is one tap back from
either.

- **Header:** the workout's name, the gym and the minutes. Until the session
  starts, tapping the gym switches it, the same pick as Today's, for the day. The
  rotation picks the workout, or [you do](log-anytime.md). Once a set is logged, the header reads "5 sets done"
  and **Finish** sits at its right.
- **The path:** the warm-up's island, then one island per block, with the plants
  grown so far. The cat stands on the one you're at.
- **A row per lift** beside its island: the name, then one line.

| The lift is | Its line |
| --- | --- |
| To do | `3 × 6–8` |
| Half done | `2 sets left`, in bold |
| Put off | `Later`, in bold, then `3 × 6–8` |
| Finished | `90 × 8, 90 × 8, 90 × 7` |
| Skipped | `Skipped today`, the name struck through |

Tapping a row opens its choices under it: **Start here** (**Go here** once the
session has started), **Swap** and **Skip today**, or **Skip the rest** once a set
is logged. A finished lift offers **Change set 1**, **Change set 2** and so on, and
a skipped one **Put it back**. A plan's `finisher` is a quiet last line with no
island: it's shown, not logged.

**Start here** goes by way of the warm-up while that isn't over, then to the lift
you picked. **Go here** on a lift put off ends its wait. The warm-up's own line
counts down, `6 moves, 10 min`, `4 moves left`, then says how it went: `Done`, `4 of
6 moves` or `Skipped today`.

The main button reads **Start with the warm-up**, then **Back to the warm-up** or
**Back to lat pulldown**, and **Finish workout** once nothing is left. A workout
without a warm-up starts with its first lift. With every lift skipped there's
nothing to save, so it reads **Leave it for today**.

## Warm-up

The warm-up comes first, so it can't be forgotten: one move at a time, on its own
island. Each has the move's name, its dose, large, and its cue. **Done** grows a
sprout. **Skip**, top right, passes over one move and leaves a stone, and **Skip the
whole warm-up** sits under the button. It skips the lighter sets too.

Then come the lighter sets of the workout's first lift, on that lift's own card:
"Warm-up set 1 of 2", at the weights the engine works out, with **Warm-up set
done** on the button. They follow the lift you start with if you pick another one,
and are left out where the engine gives no weight for them.

Nothing here is logged as a set or stored. After a relaunch with no set logged,
the session opens on the list.

## One lift at a time

From top to bottom: the top row, the scene, the strip with the last set, and the
card you log on. It fits one screen, with no scrolling at ordinary text sizes.

### The top row

- **Back** opens the list.
- **The dots**, one per lift: an outline to do, a half moon for half done, a full
  one for finished, a heavier outline in `dotLater` for put off, and a dash for
  skipped. The current lift's is larger, with a ring. Tapping them also opens the
  list.
- **The three dots** open the lift's menu, as tapping its name does.

### The scene

The sky is Home's sunset in light mode and its night in dark mode, whatever the
time: the sun is the rest timer here, so there has to be one.

- The current lift's island sits low in the middle. Tapping a plant or a stone
  opens that set to change it.
- The next lift floats at the upper right, with its name and "next". At the upper
  left is one lift that is half done or put off, with "1 set left" or "later".
  Tapping either goes there.
- Each lift keeps one plant for the session. The five kinds (pine, tulip,
  sunflower, mushroom, berry bush) are dealt out in the workout's order, so the two
  lifts of a pair always differ. Plants fill the island from the left, stones from
  the right. Past six sets the spots go in two rows.

### The card

- **One line:** `Set 2 of 3, last set 90 × 8`. On the first set it is last time's
  first set instead, `last time 90 × 8`, and for a lift with no history, `first
  time, find a weight that fits`.
- **Skip**, top right, passes over this set. The next one keeps its own number: with
  one set logged and one skipped, the card reads `Set 3 of 3`.
- **The lift's name**, then the weight on the left and the reps on the right, each
  with a caption: "lb one side · 180 both" and "reps, aim for 6–8". "Each side" is
  added where the exercise is counted per side.
- **The main button:** `Log set 2`.

A set opens at the engine's weight and last time's count, as it does today: the
suggestion for the first set, then the weight of the set before. Correct that set,
and the open one follows, unless you had already changed its numbers.

### The weight

Drawn as what you load, which also says what the number counts:

| Drawn as | When | The number | Caption |
| --- | --- | --- | --- |
| A plate | It loads with plates, a barbell included | One side. The bar or empty machine is left out | `lb one side · 180 both` |
| A dumbbell | `per_hand`, or a single weight you hold | One dumbbell | `lb each hand · 40 both`, or `lb` |
| A pin stack | Any other machine or cable | The number at the pin | `lb` |
| A pin stack | `assistance` | The help | `lb of help, less is harder` |
| Nothing | `bodyweight` | Reps only, larger | |

**Swipe it up or down** to change it, like the iPhone's timer: up is more, one of
your weight steps at a time. A weight typed between two steps keeps its place on
the wheel.

- **Plates and dumbbells** show the number alone. The ones above and below fade in
  while it turns. When your finger is off and it has stopped, they fade out and the
  number drops into place: the plate thuds, the dumbbell rocks.
- **A pin stack** always shows the weights above and below, and tapping one moves
  the pin there.
- **Tapping the number** opens the number pad.

Everything is in pounds, and nothing converts. On plates the step counts one side
too: a 5 lb step adds 10 lb in all.

### The reps

Tap the paw print you got to, or drag along them. There are enough rows to reach
the top of the target, up to 20, and the prints past the top are fainter. The
number above opens the number pad, which also goes past 20. Seconds, meters and
steps have no paw prints, only the number.

### The number pad

The app's own, inside the card: ten digits, a point for weights, delete, and
**Done** where Log was. The first key replaces the whole number, and Done with
nothing typed keeps the old one. The number not being typed dims, and the small
islands and the strip step aside. The iPhone's keyboard is never used for numbers.

### Logging

1. The set is saved the moment you tap.
2. The next lift's card opens at once and the rest starts, so nothing you tap
   meanwhile is lost. Only Log waits for step 3, so tapping it twice can't log a set
   of the next lift.
3. A plant grows on the island and the cat cheers, for under a second. Then the next
   lift's island glides down to the middle and the cat hops onto it.

With nothing left to do, the list comes back, with **Finish workout** on its button.

**The strip** above the card then holds the set just logged: `90 × 8`, and under it
`Barbell back squat, 2 sets left`. After the numbers it says how the set went, only
when there is something to say: `+1 rep` or `+5 lb` in `accentText` when it beat last
time's same set, `below 6` in `warn` when it failed.

At its right, **Reps left?** with 0, 1, 2 and 3+. A pick shrinks to `2 left`;
tapping that brings the choices back, and picking the same one again clears it. A
long name is cut short before these get smaller than 44 pt, and what's left of the
lift never is. The strip stays until
the next set is logged, and never holds you up.

### Changing a set

Tapping the strip, a plant or **Change set 2** opens that set on the card, with
**Save set**, **Remove set** and **Cancel**. The same card has its reps left and
**Add a note**, saved with the rest or dropped by Cancel. A skipped set opens with
**Log it after all**. Then you're back where you were, with the numbers you had
there.

### The lift's menu

The lift's name with its cue and notes, then only the rows that apply:

| Row | When | Does |
| --- | --- | --- |
| Loads with plates | Any `total` lift but a dumbbell | Switches between a plate and a pin, kept for this lift at this gym |
| Weight step | It has a weight | 5, 2.5, 1 or 0.5 lb, kept for this lift at this gym |
| Add a drop | The exercise allows drop sets | Below |
| Add weight | A bodyweight lift | Brings up the dumbbell, for a weighted version |
| Swap for another lift | The plan lists swaps and no set is logged yet | Below |
| Do it later | Another lift is left | Puts it off; it comes back at the end |
| Skip today, or Skip the rest | Always | Below |
| History | Always | Opens the exercise's history |
| Finish workout | A set is logged | Asks first when something is left |

While a logged set is being changed, or a skipped one taken back, the lift can't make
way for another: Swap, Do it later and Skip are left out. What you pick happens once
the menu is out of the way, so the cat's leap to the next island can be seen.

**A drop** opens on the same card, before you log: "Set 3, drop 1", at last time's
same drop, else about 20% lighter with the set's count. The button reads `Log set 3
with 1 drop`, and **Remove the drop** sits under it. A switch above the numbers goes
between the set and its drops. More can be added the same way. In the strip it reads `120 × 10, then 95 × 8`.

## Which lift comes next

One function in the engine answers this, and the island in the sky, the card that
opens after logging and the Lock Screen all ask it.

**In the plan's order:**

- Round by round through a block, then the next block, passing over sets already
  logged or skipped.
- A pair you start with its second lift keeps alternating from there.
- When its partner is finished, skipped or put off, a lift runs as straight sets
  and rests like them.
- A lift you put off comes back once everything else is over. Put off another when
  only waiting lifts are left, and their wait ends: there's always one to go on to.

**When you mix pairs,** it follows you. Any lift can be opened at any time, from the
list or the sky, say because a machine is taken. From there:

1. Back to whatever is half done, the one that has waited longest first.
2. With nothing else half done, on through the pair you're in.
3. When two lifts are left without their partners, because those were done together,
   the two run together.
4. Otherwise, back to the plan's order.

So after a set of A1 and one of C1, those two take turns until both are finished.
Then C2 and A2 do, and then it's B. Start with C instead of A, and it stays with C
until that pair is done.

- A lift you put off isn't half done for this: it still waits for the end.
- Two lifts whose partners were skipped aren't put together, since nothing was mixed.
- "Longest" goes by when each lift's last set was logged, so it's the same after the
  app was closed.

## Rest

Logging a set starts the plan's rest for it. The sun grows and shows the time
left, counting down to the top of the window, with a ring that drains around it.

The short rest is for the lift you alternate with, whether that's its partner or one
mixed in. A new round, a lift without its partner and a fresh start after a finished
lift get the longer one.

| Phase | When | The sun | The cat |
| --- | --- | --- | --- |
| Resting | Before the window's lower end | `0:42`, `skip` | Asleep |
| OK to go | From the lower end to the upper | `0:12`, `skip` | Awake |
| Go | Past the upper end | `Go` | Awake |

- Tapping the sun skips the rest, or puts it back once it says Go. Logging the next
  set ends it too: the timer never holds you back.
- The cat falls asleep once it has landed on the next lift's island, not in the air.
- While a number is typed the sun steps aside with the small islands. Where a short
  scene leaves no room over the plants, it takes the next lift's place in the sky.
- There's no rest after the last set, none after a skipped one, and none in a workout
  [added for an earlier day](log-anytime.md#for-an-earlier-day), which has no warm-up
  either. Skipping a set
  leaves a rest that's already running alone.
- It is worked out from the time the last set was logged, so it's still right after
  the app was closed. A rest that's over by then doesn't come back. A skipped one
  does, until its time is up, since the skip isn't stored.
- Off screen, the notification from [v0.1](v0.1.md#rest-alert) still says when it's
  time, by the lift's name: "Go · Lat pulldown".

## Skipping, putting off and swapping

**Skip** works on one set, one warm-up move or a whole lift, and all of it can be
undone. A lift is finished when every set is logged or skipped. **Skip today**
skips all its sets, and **Skip the rest** what's left of them. Skipped sets come
off the session's total, so "5 of 24 sets logged" stays honest. In the engine
they're sets that weren't done, which already means the weight doesn't go up next
time if too few were.

**A swap** takes over the lift's sets and target. The sheet shows the plan's own
swaps, best first, each with the drawing of what you'd load and what you did last
time: a dumbbell, `Goblet squat`, `Last time 40 × 10`. One with no weight has a paw
print. So the pick is about what's free and what you know, not a list of names.
Tapping one swaps it in. A swap keeps its own history and opens at its own last
weight.

- It lasts for today. **Keep it from now on**, a switch under the lifts that starts
  off, makes it stick for this workout at this gym. The plan's file never changes.
  Swapping back with the same switch on ends it, and Today's preview and Home follow
  a kept swap.
- The plan's own lift heads the sheet after a swap, so you can swap back. Its cue is
  left out, since it's advice for the other lift.
- Only a lift with no logged set can be swapped, so a set never ends up under the
  wrong exercise. After that, put it off or skip the rest.

## Starting, leaving and finishing

- **The session is saved when you start it,** with the warm-up, Start here or the
  first lift, and with the skips and swaps made on the list. Before that nothing is
  saved, and leaving the list forgets them, except a kept swap.
- **Leaving the list** goes back to Home or Today and keeps the session open. With
  no set logged, it's dropped.
- **Swiping in from the left edge** does what the back button on that screen does: from a
  lift or the warm-up to the list, and from the list out of the workout.
- **Finish** opens a sheet that names what isn't done, with **Finish workout** and
  **Keep going**. When nothing is left, the list's main button finishes straight
  away. Either way you land on the tab you started from.

## The Lock Screen

A Live Activity shows the session on the Lock Screen and in the Dynamic Island,
from the first lift's card until Finish.

- **The sun is the rest** here too, on the live session's sky: a countdown the system
  runs by itself inside a ring that drains. It stops at `0:00` with the ring empty, and
  turns to `Go` when iOS draws the card again. After a rest under two minutes that can
  be up to two minutes from the set, so `0:00` has to say it alone. With no rest the
  sun is small.
- **The next set:** `Lat pulldown`, and `Set 2 of 3` under it.
- **One button,** `Log 120 × 10`, at the numbers on the card, the ones you had already
  changed and any drops included. It logs the set, moves on to the next lift and
  starts its rest, without opening the app. A set that went differently is fixed from
  the strip afterwards. With no weight to suggest yet there is no button, and the line
  reads `Set 1 of 3, find a weight`.
- **The cat** sits on the button, asleep while you rest and awake once it says `Go`.
- **Once nothing is left** it cheers beside `That was the last set` and `Tap to finish
  the workout`.
- Tapping anywhere else opens the app on that set.
- **In the Dynamic Island:** the next set's numbers and the countdown. A lift's name
  doesn't fit beside the camera, so it shows when the island is held open, with the sun,
  the cat and the same button.

iOS sets some limits. A button works only once Face ID has unlocked the phone. An
activity lasts at most 8 hours, and may be cut off above 160 pt high. A closed app
can't redraw it, so the change to "Go" uses the activity's stale date, set to the
end of the rest. The notification stays, since it makes the sound.

The button runs in the app's process, through the same code as Log on the card,
which reads the open session from the database. So it works after iOS has closed
the app, and needs no shared folder between the app and the extension. The button
carries its set: the lift, the set's number, and what it says. A second tap finds that
number taken and logs nothing.

It keeps up with the session's screen: a new set, a rest skipped, a weight changed,
once the numbers settle. A session left open stays, without its rest. One that is
finished, dropped or settled from an earlier day goes. Swiped away, it comes back the
next time the session is opened. Where iOS draws the Lock Screen dark, as on the
always-on display, the sky is the night's.

## Motion

| Token | What moves | Animation | With Reduce Motion |
| --- | --- | --- | --- |
| `grow` | A new plant | From nothing to full size, 0.65 s with a bounce | Appears |
| `glide` | Islands moving between the sky and the middle | A 0.65 s spring | Crossfade |
| `leap` | The cat, to the next island | 0.65 s, 54 pt high, a squash at each end | Crossfade |
| `reveal` | The numbers either side of a turning plate or dumbbell | In over 0.16 s; out over 0.34 s | Shown and hidden at once |
| `thud` | A plate as its weight lands | 4 pt down and back, 0.38 s | None |
| `rock` | A dumbbell as its weight lands | 3.5° one way, 2° the other, 0.46 s | None |
| `sunrise` | The sun growing as a rest starts, shrinking as it ends | 0.5 s with a bounce | Appears at its size |

The cat blinks as it does on Home. Hills and sky stay still, and only the sun
redraws each second.

## Haptics

Feel can't be judged in a drawing, so these are starting points, tuned on the
phone (question 194).

| Moment | Feel | Starting point |
| --- | --- | --- |
| The weight passes a step, or the reps a paw print | A faint tick, the same on all of them | `.selection` |
| A plate lands | One deep thud | Core Haptics: a tap at intensity 1, sharpness 0.1, over a 0.08 s rumble at 0.4 |
| A dumbbell lands | Two quick knocks, the second softer | Core Haptics: taps 0.09 s apart, 0.8 then 0.45, sharpness 0.4 |
| A pin lands | One sharp click | Core Haptics: a tap at intensity 0.8, sharpness 1 |

A weight lands once, when it has stopped and your finger is off, and only if it
changed. A typed one lands on Done. The other haptics stay as they are: set logged,
superset done, rest over and workout saved. Skipping, moving between lifts, reps
left and the pad's keys are silent.

## Accessibility

- The scene reads as one sentence, "Barbell back squat, 1 of 3 sets done. Next, Lat
  pulldown", then the plants and the small islands as buttons: "Set 1, 90 by 8,
  change".
- Weight and reps are adjustable with VoiceOver's swipe up and down. The weight
  reads its caption: "90 pounds one side, 180 both".
- The dots are one button: "The whole workout, 3 of 9 lifts finished".
- Shape as well as color tells the dots, plants and stones apart.
- As text grows, the scene gives up height first. At the accessibility sizes the
  small islands go, reps sit under the weight, and the card scrolls.
- Every target is at least 44 pt, and the screen stays awake during a session.

## New tokens

They go into the design tokens with the build. Sky, sun and hills are Home's, and
type sizes are the ones that exist: `numberTyping` on the weight, `number` for reps,
`title` for the name and the time left, `headline` on the button.

| Token | Used for | Light | Dark |
| --- | --- | --- | --- |
| `strip` | Behind the last set | `#FFF1DF` | `#1B1917` |
| `iron`, `onIron` | Plate, dumbbell, the pinned weight and what it lifts above it; their numbers | `#3B3F49`, white | `#57504A`, white |
| `ironSoft`, `onIronSoft` | The weights left on the stack under the pin; their numbers | `#A9AEB8`, `#0B0B0C` | `#3F3A35`, white |
| `pin` | The pin | `#E8603C` | `#E8603C` |
| `paw`, `pawEmpty` | Reps done, and to go | `#E07A2C`, `#D5D9DF` | `#FFAD66`, `#544D46` |
| `turf`, `turfShine`, `turfLip` | An island's grass | `#97D163`, `#B7E58B`, `#5C9E33` | `#6E9A40`, `#86B454`, `#4A6E2A` |
| `earth`, `earthShade` | Under it | `#8C5A41`, `#6E4331` | `#5A463C`, `#43332B` |
| `soil` | A set to go | `#3C5A14` at 30% | `#141E08` at 40% |
| `stone`, `stoneShine` | A skipped set | `#8F877B`, `#BDB5A8` | the same |
| `trail` | The dots between islands, and the lines between lifts | `#501E00` at 16% | white at 13% |
| `dotLater` | The dot of a lift put off | `#9C3D0C` | `#FFB27F` |
| `skySoft` | Small text on the sky | `#5B2E14` | `#E4EEE9` |

The token tests check every text at 4.5 : 1. `dotLater` falls short of that on part
of the sky, so it colors only the dot; `Later` and `2 sets left` stand out in heavier
`ink`. The empty paw prints and the sun's ring (2.5 : 1) fall short of the 3 : 1 for
shapes, which is allowed because a number beside them says the same thing.

## Data

**The plan file.** Version 1.2 of the program spec adds one optional field to an
exercise, `loaded_with`: `plates`, `pin` or `dumbbell`. Left out, `per_hand` means a
dumbbell and anything else a pin. A `total` exercise loaded with plates is counted
one side. Older files stay valid, and the sample plan uses the field.

**The database,** in the next free migration:

| Change | Holds |
| --- | --- |
| `session_exercise.loaded_with` | How the weight was counted that day; empty in older sessions |
| `session_exercise.sets_skipped` | How many sets were passed over, 0 to start |
| `session_exercise.put_off` | 1 while the lift waits for the end |
| New table `machine_load` | Your plates or pin, by exercise and gym |
| New table `kept_swap` | The swap you kept, by workout, gym and the plan's exercise |

A swap for the day needs nothing new: the lift's row takes the other exercise. No
logged number is rewritten. A weight from before this version is read the way the
exercise is counted now, so a full bar typed as a total back then needs fixing by
hand.

**In `CoreEngine`,** as pure functions:

| Function | Gives |
| --- | --- |
| `nextSet(in:after:)` | The order above, over a session's slots with their logged, skipped and put-off sets, and when each was last logged |
| `puttingOff(_:in:)` | The slots once one is put off, with the others' wait over if only waiting ones are left |
| `Slot.choices(besides:)` | What can take the place of the lift in a slot: the plan's own first, then its swaps |
| `rest(after:in:of:)` | The rest for a set, straight-set rest once a partner is out |
| `Program.applying(keptSwaps:gym:)` | The plan with kept swaps in place, so Today, Home and the session agree |
| `suggestion(…)` | As now, but it looks back only at sessions counted the same way: one side never follows a full number. Home's climbs and stalls do the same |

`rest(after:in:of:)` takes a set's number among those that are over, skipped ones
included, not the number it's stored under. Otherwise a pair with a skipped set
would rest as if its round had ended.

`Persistence` gains skipping, putting off, swapping and the two tables. Switching a
lift between plates and a pin changes the open session and your pick for that gym
in one step. It's allowed after a set is logged, since it corrects what the number
counted.

## What changes elsewhere

- **Past sessions** open in the whole-workout list, finished: the same islands and
  rows, with **Change set** and, at the foot, **Delete session**.
- **An exercise's history** opens from the lift's menu, too.
- **Today** is [one island](today-and-history.md#today), with the plants its lifts have
  here.
- **Plan updates** drop a kept swap that no longer fits, as
  [their spec](plan-updates.md) says.
- **Body weight** can be shown in kilograms; see [Home](home.md#body-weight).

## Built in three parts

1. **The screen,** with skip, swap and putting off: the plan field, the migration
   and the engine first, then the list, the lift and the rest. The order for mixed
   pairs came last, once it was settled.
2. **The Lock Screen,** drawn by a widget extension. That one can be signed with a free
   account is checked on the iPhone before it's merged.
3. **Pounds or kilograms** for body weight.

## Not in this slice

- Swapping a lift after its first set, or for one the plan doesn't list.
- Sets beyond the plan's number.
- Logging a changed weight or count from the Lock Screen.
- New poses for the cat; the ones from Home are used.
- Exercise demonstrations with posture tips.

## Done when

- Engine tests cover: the order with uneven sets, a skipped set, a skipped lift, one
  put off and one swapped; pairs mixed in any way; the rest beside a finished
  partner; kept swaps; and a switch between plates and a pin.
- Migration tests run it on a copy of an older database with every row unchanged.
- An open session survives closing the app with its skips, swaps, put-off lifts and
  rest in place.
- On the iPhone:
  - a whole workout is logged one-handed, with a skip, a swap, a lift put off and a
    drop set;
  - the wheel, the plants and the islands hold 120 Hz, checked in Instruments;
  - a rest runs out on the locked screen, and the next set is logged there;
  - each landing can be told apart with eyes closed.
- The accessibility list holds, in both modes.

## How these were chosen

**One lift at a time, not the braid.** The braid showed everything at once, and in
the gym it took effort to find the current lift. A plain one-lift layout was clear
but looked like any other app. The islands keep one lift in front and say the rest in
pictures.

**A swipe on the weight, not a ruler.** The ruler was one more element, with small
marks to read. Everyone knows the iPhone's timer, and the plate itself becomes the
control.

**One side for plates.** It's how people count when loading a bar, and the empty
weight of a machine is often unknown. Logging the total was the other option. What
the number counts is stored with each session, so a lift that moves from plates to a
pin can't mix the two.

**A tap on the paw prints, not a second wheel.** Two wheels side by side are easy to
confuse. Counting in fives reads faster than a number alone.

**No +15 s.** The timer never stops you logging late, so extra time needs no
button.

**`0:00` on the Lock Screen, not an alarm.** Only an iOS alarm changes the moment a rest
is up while the app sleeps. It would sound through silent mode and need one more
permission, and the rest's notification already makes the sound.

**A sheet to finish, not a long hold.** A hold protects against a slip but says
nothing. The sheet names what isn't done, which is when stopping by mistake matters.

**Skipped sets are a count.** Storing which set was skipped was the other option. It
would number the logged sets with gaps, and "last time's second set" would stop
lining up.

**Kept swaps stay on the phone.** Writing them into the plan would need the phone to
edit the plan's file, and the next published version would undo it.

**Mixed pairs follow you, not the plan.** Going back to the plan's order was the other
option. After A1 and C1 it opened A2, a third lift, with two already half done. If you
mixed them there was a reason, so the app finishes what you started first.
