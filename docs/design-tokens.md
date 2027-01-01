# Design tokens

Every color, size, curve and haptic the app uses, by name. Views read these names
and never hardcode a value, so the look can change in one place. The values come
from the first live-session mockup (an inline braid, since replaced by the
islands), the island session's prototype, and the Today and exercise-history
wireframes, in light and dark mode.

The mockup was drawn at 402 × 874, the iPhone 17 Pro's screen in points, so its
pixel values are used here as points unchanged.

Swift names such as `.snappy(duration: 0.24)` are the starting point for the
design system module. Springs and haptics get tuned on the phone, since a drawing
can't show how they feel; when a value changes there, it changes here too.

## Color

Each screen is built in layers: `page`, then `surface` for whatever is open, then
`control` and `field` for the things you touch. Layers are told apart by color
steps, not outlines.

| Token | Used for | Light | Dark |
| --- | --- | --- | --- |
| `page` | Screen background | `#EEF0F3` | `#262421` |
| `surface` | Sheets, cards | `#FFFFFF` | `#302D29` |
| `control` | The pill of a switch | `#FFFFFF` | `#36322E` |
| `field` | Fills inside a surface: a switch's track, a held key of the number pad, ring tracks | `#EEF0F3` | `#423D38` |
| `switchTrack`, `switchTrackOnSky` | Under Train's switch, which isn't on a card: on `page`, and on the trail's sky | `#E1E5EA`, white at 42% | `#423D38`, black at 24% |
| `fieldTyping` | Behind a number while it is typed | `#E4F0DA` | `#3E4A2C` |
| `track` | Empty medallion rings, and the outline of what isn't done yet | `#CBD1D8` | `#544D46` |
| `tickMajor` | Ruler ticks that carry a label | `#A3A9B1` | `#857D72` |
| `tickMinor` | Ruler ticks between labels | `#D3D8DE` | `#4E4842` |
| `ink` | Main text; the main button's fill | `#0B0B0C` | `#F7F3EC` |
| `inkSoft` | Secondary text: units, cues, last time, ruler labels | `#4F555D` | `#CFC7BA` |
| `inkOnFill` | Text on the main button or on an accent fill | `#FFFFFF` | `#16140F` |
| `accent` | Ribbon already done, history beads, rings, the ruler marker, the reps left you picked | `#3F7D1F` | `#B8E86B` |
| `accentText` | Accent-colored words: "up next", a beaten number | `#356B19` | `#B8E86B` |
| `accentSoft` | The hold-to-finish fill, the lighter-week card, chips that show a gain | `#E2EED8` | `#B8E86B` at 22% |
| `warn` | A failed set: its numbers and hollow bead; removing a set | `#C2410C` | `#FFA574` |
| `overlayOnInk` | The medallion's fill on a main button | `#FFFFFF` at 12% | `#16140F` at 10% |
| `ringOnInk` | The medallion's ring track on a main button | `#FFFFFF` at 25% | `#16140F` at 22% |
| `accentWash` | The area under the history staircase | `#EAF3E3` | `#B8E86B` at 13% |
| `sheet` | Home's page, under the scene; the lift and weight tiles sit on it | `#FFFFFF` | `#262421` |
| `climbTile` | A climbing lift | `#DDF3C8` | `#35452A` |
| `climbHill` | Under its staircase | `#A5DA78` | `#5A7F35` |
| `climbInk` | Its gain, such as "+7.5 lb" | `#2F6114` | `#C9F285` |
| `climbGain` | The same on a Train tile's landing, over `climbHill` | `#2F6114` | `#FFFFFF` |
| `nudgeTile` | A stalled lift | `#FFDFBF` | `#5C3F2A` |
| `weightTile` | Body weight | `#CDECF6` | `#23474F` |
| `weightHill` | Under its line | `#93D0E4` | `#35697A` |
| `weightLine` | Its line and dot | `#1F6C86` | `#A9E0F0` |
| `flag` | A flag on a lift or a goal | `#FF7A59` | `#FF7A59` |
| `pole` | What the flag flies from | `#6B4B38` | `#F7F3EC` |

The ruler's ends fade from `surface` to clear over 56 pt, rather than adding a
color.

### Home's scene

The scene picks its own colors, since a sky follows the clock or the moment as
well as light and dark mode. Each sky is a gradient; dark mode's versions are
always dark, and its morning, sunset and night are the same one.

| Sky | Top | Middle | Low | Text |
| --- | --- | --- | --- | --- |
| Morning | `#86D3F0` | `#C9ECF0` | `#FFF1C4` | `#0B0B0C` |
| Sunset | `#FF9E5E` | `#FFC07A` | `#FFE7AE` | `#0B0B0C` |
| Night, and dark mode's morning and sunset | `#12303B` | `#1F4A50` | `#3C716A` | `#FBF6EA` |
| Rain | `#8FBBCB` | `#B4D3DB` | `#DCEBEA` | `#0B0B0C` |
| Rain, dark mode | `#1C343D` | `#2A4A55` | `#3E6670` | `#FBF6EA` |
| Sunburst | `#FFC637` | `#FFD968` | `#FFF1B8` | `#0B0B0C` |
| Sunburst, dark mode | `#4A3310` | `#6A4A16` | `#94691F` | `#FBF6EA` |

| On the steps | Under a light sky | Under a dark sky |
| --- | --- | --- |
| Reached: grass, face, text | `#7FD043`, `#3F7D1F`, `#FFFFFF` | `#B8E86B`, `#47752B`, `#FFFFFF` |
| Waiting: grass, face, text | `#D3ECAE`, `#AFD787`, `#24400F` | `#5F9474`, `#33645A`, `#E4F3E2` |
| Waiting flag | `#FFFFFF` | `#7FA79B` |

Flowers are coral `#FF7A59` or white with a `#FFC93C` heart; a comeback's is gold
`#FFC21A` with a `#B4610A` heart. The hills, clouds and the rest are in
`Scene.swift`. The token tests check the text on every sky, step and tile at
4.5 : 1 or better.

### The live session's islands

On Home's sunset, or its night in dark mode. The Train tab's trail of past sessions
uses the same islands on Home's morning.

| Token | Used for | Light | Dark |
| --- | --- | --- | --- |
| `turf`, `turfShine`, `turfLip` | An island's grass | `#97D163`, `#B7E58B`, `#5C9E33` | `#6E9A40`, `#86B454`, `#4A6E2A` |
| `earth`, `earthShade` | Under it | `#8C5A41`, `#6E4331` | `#5A463C`, `#43332B` |
| `soil` | A set or warm-up move to go | `#3C5A14` at 30% | `#141E08` at 40% |
| `stone`, `stoneShine` | A skipped one | `#8F877B`, `#BDB5A8` | the same |
| `trail` | The dots between islands, and the lines between lifts | `#501E00` at 16% | white at 13% |
| `skySoft` | Small text on the sky | `#5B2E14` | `#E4EEE9` |
| `dotLater` | The dot of a lift put off | `#9C3D0C` | `#FFB27F` |
| `sunRing`, `onSun` | The ring that drains around the rest, and the words in it | `#E8805A`, `#2B1206` | the same |
| `strip` | Behind the set logged last | `#FFF1DF` | `#1B1917` |
| `iron`, `onIron` | A plate, a dumbbell, the pinned weight and what it lifts above it; their numbers | `#3B3F49`, `#FFFFFF` | `#57504A`, `#FFFFFF` |
| `ironSoft`, `onIronSoft` | The weights left on the stack; their numbers | `#A9AEB8`, `#0B0B0C` | `#3F3A35`, `#FFFFFF` |
| `pin` | The pin | `#E8603C` | `#E8603C` |
| `paw`, `pawEmpty` | Reps done, and to go | `#E07A2C`, `#D5D9DF` | `#FFAD66`, `#544D46` |
| `onPaw` | The count on a paw print, on a Train tile | `#2B1206` | `#2B1206` |

The sun is the sunset's in light mode and the moon's color in dark mode. `sunRing`
is about 2.5 : 1 on it, which is allowed because the time inside says the same thing;
`onSun` is over 15 : 1.

The plants are drawings in the asset catalog, the same in both modes: a pine, a
tulip, a sunflower, a mushroom, a berry bush, and the warm-up's sprout.
`FloatingIsle` in `DesignTokens` says where each stands.

### The launch and the cat's eyes

The same in both modes, since the launch screen has the icon's green whatever the
mode: ground `#3F7D1F`, disc `#568F3A`, ring `#FFFFFF` with `#80AA6B` for the third
still to fill. As the circle becomes an eye, the ring and pupil turn `#43332B` and
the disc turns `#7FC25B`, with `#B4E07F` light at the bottom.

### Contrast

Checked against WCAG AA: 4.5 : 1 for text, 3 : 1 for shapes that carry meaning.

| Pair | Light | Dark |
| --- | --- | --- |
| `ink` on `page` | 17.2 | 14.0 |
| `inkSoft` on `page` | 6.6 | 9.2 |
| `inkSoft` on `field` | 6.6 | 6.4 |
| `accentText` on `surface` | 6.4 | 9.7 |
| `warn` on `page` | 4.5 | 8.0 |
| `inkOnFill` on `accent` | 5.0 | 13.0 |
| `inkOnFill` on `ink` (main button, chart callout) | 19.7 | 16.6 |
| `accentText` on `accentSoft` (gain chips) | 5.3 | 5.5 |
| `accent` on `page` (shape) | 4.4 | 10.9 |
| `accent` on `accentWash` (staircase line, beads) | 4.4 | 6.9 |
| `track` on `surface` (shape) | 1.5 | 1.7 |
| `tickMajor` on `surface` (shape) | 2.4 | 3.4 |

Every text pair passes. `warn` on the light `page` passes with almost no margin,
so it must not get lighter.

`track` and the light `tickMajor` fall short of 3 : 1. Both are allowed because
text beside them says the same thing: medallions carry their
letters, and every major tick has a number under it. If either ever stands
alone, it needs a darker value.

## Type

One family, Funnel, in both modes, as two faces: Funnel Display for `headline`
and every size above it, and Funnel Sans, drawn for small text, for `body` and
every size below. Both are free under the SIL Open Font License and ship inside
the app with their license file, as four static cuts of the variable fonts
(Display at heavy; Sans at semibold, bold and heavy), about 140 KB together.

Funnel's digits are all one width, so weights and timers don't shift as they
change; views still ask for tabular (monospaced) digits. Each size scales with
Dynamic Type, relative to the iOS text style listed.

Three weights only: heavy (800, the family's heaviest) for anything you read
first, bold (700) for secondary labels, semibold (600) for subtitles and cues.

| Token | Face | Size / line | Weight | Scales with | Used for |
| --- | --- | --- | --- | --- | --- |
| `runTimer` | Display | 88 / 92 | heavy | largeTitle | The time left in a part of a run |
| `number` | Display | 48 / 52 | heavy | largeTitle | Weight and reps being set |
| `numberFraction` | Display | 28 / 30 | heavy | title | The decimal part, smaller on purpose |
| `numberTyping` | Display | 40 / 52 | heavy | largeTitle | A number while it is typed, so the field fits |
| `display` | Display | 30 / 33 | heavy | title | Home's headline, two lines at most |
| `title` | Display | 24 / 28 | heavy | title2 | Screen title |
| `timer` | Display | 21 / 24 | heavy | title3 | Rest countdown |
| `headline` | Display | 18 / 23 | heavy | headline | Exercise name in the open band, main button label |
| `body` | Sans | 15 / 19 | heavy | subheadline | Lift names in lists, quiet buttons, the reps left |
| `callout` | Sans | 14 / 18 | semibold to heavy | callout | Screen subtitle, the RIR question, text buttons |
| `footnote` | Sans | 13 / 17 | semibold or heavy | footnote | The exercise cue, the result line |
| `caption` | Sans | 12 / 16 | bold | caption | Rep ranges, last time, drop-set lines, the rest caption |
| `tag` | Sans | 11 / 14 | heavy, 0.08 em tracking | caption2 | All-caps labels (A1, PLAN) |
| `micro` | Sans | 10 / 13 | bold | caption2 | Ruler labels, the "last" notch |

In SwiftUI each token is `Font.custom(_:size:relativeTo:)`. The line heights came
from the rounded system face and were checked against Funnel's own metrics in the
live session's high-fidelity pass. Both faces have a natural line of 1.25 × the
size (ascender 1.0, descender 0.25), a cap height of 0.675 and an x-height of 0.5.
Text that can wrap or has descenders gets at least the natural line, so
`headline` went from 22 to 23 and `micro` from 12 to 13. The display sizes stay
tighter than natural (48 / 52, not 60) because they set one line of digits or
capitals, which reach only the cap height and leave the ascender's top third
empty.

## Spacing

A 4-point base, plus 2 for hairline gaps between stacked lines of text and 20 for
the screen's side margins.

| Token | Points | Used for |
| --- | --- | --- |
| `space.xxs` | 2 | Between a title and its subtitle |
| `space.xs` | 4 | Inside small groups |
| `space.s` | 8 | Between chips, between header items and the list |
| `space.m` | 12 | Between header items, between rows of controls |
| `space.l` | 16 | Inside buttons |
| `space.inset` | 20 | Screen side margins |
| `space.xl` | 24 | Between sections |
| `space.xxl` | 32 | Between screen-level blocks |
| `space.xxxl` | 48 | Empty-state breathing room |

The first mockups also used 3, 6, 9, 10, 13 and 14. The high-fidelity live session
moves them to the nearest step (3 to 4, 6 and 9 to 8, 10, 13 and 14 to 12). The
bottom bar's 28 is the home indicator's area, which the safe area supplies, so it
is not a token.

## Corners

| Token | Value | Used for |
| --- | --- | --- |
| `radius.field` | 12 | Text fields, the highlight behind a typed number, the weights of a pin stack |
| `radius.card` | 24 | Cards: the Train tab's tiles, the history chart and Recent list |
| `radius.button` | 22 | Every button with a label: main, secondary, toggle and small (see Buttons) |
| `radius.capsule` | half the height | Pills and bars: switches, the target chip, the tab bar, ruler marks |

Corners use Apple's continuous ("squircle") curve, not a plain circular arc. The
card radius came with the Today wireframes, the first screens with cards, and so
did the move of labelled buttons off the capsule. The live session's main button
moved to it in its high-fidelity pass.

## Elevation

One shadow, `lift`, for things that float over what's behind them, such as the
callout on the history chart.

| Token | Light | Dark |
| --- | --- | --- |
| `lift` | `#141E28` at 10%, 8 pt down, blur 20 | black at 38%, 8 pt down, blur 20 |

SwiftUI's shadow radius is about half a design tool's blur, so blur 20 starts as
`radius: 10` and gets checked on the phone.

## Sizes

| Token | Points | Notes |
| --- | --- | --- |
| `size.touch` | 44 | The smallest tap target, invisible padding included |
| `size.backSwipe` | 60 | How far a finger comes in from the left edge before the page goes back |
| `size.mainButton` | 60 high | Full width, `radius.button` |
| `size.ring` | 4 | Line width of every ring: medallions and the rest timer |
| `size.ruler` | 48 high | Body weight's ruler: 12 pt per step; marker 3 × 24 |
| `size.rulerStep`, `size.rulerTick*` | 12 per step; ticks 24 high with a label, 12 between, 2 wide | The marker (`size.rulerMarkerWidth`, 3) is as tall as a labelled tick |
| `size.switchHeight` | 44 high, pill inset 4 | A `field` track and a `control` pill that glides: the gym switch, and Train's Exercises and Sessions switch |
| `size.trainSwitch` | 220 wide | Train's switch, beside the tab's name |
| `size.unitSwitch` | 112 wide | The same switch between lb and kg, beside the goal weight |
| `size.letterMedallion` | 32 | A workout's letter beside its name on the Train tab, ringed 3 pt |
| `size.todayScene`, `size.todayIsle` | 404 high, 298 wide | Today's scene at its shortest, and its island. Both halve at the accessibility text sizes. `FloatingIsle.workout` says where the lifts stand |
| `size.todayRow`, `size.todayLoad`, `size.todayPlant` | 50 at least, 36, 44 | A lift on Today's list, the drawing of what you load, and the plant that takes its place |
| `size.buttonMedallion` | 40, or 36 in a small button | Ring 3 pt wide |
| `size.mascotSlot` | 96 | The cat in an empty state, beside its duotone icon |
| `size.mascotNote` | 64 | The cat on the question about rest alerts |
| `size.scene` | 440 | Home's scene at its shortest, under a sheet with a 32 pt corner |
| `size.detailButton` | 64 | A main or secondary button with a second line |
| `size.listIsle`, `size.listRow`, `size.listCat` | 112 wide, 104 high, 42 | The whole-workout list: an island, the least its row takes, and the cat on it |
| `size.listChoice` | 100 | The least width of a choice under a lift, where they don't fit on one line |
| `size.liftTile`, `size.liftTileLoad` | 136 at least, 60 | A lift on the Train tab, and the weight on its stairs. `ClimbTile` works out the stairs |
| `size.trailIsle`, `size.trailRow`, `size.trailCat` | 124 wide, 112 high, 44 | The Train tab's trail: a past session's island, the least its row takes, and the cat on the newest. `Trail` says where the islands and their dots go |
| `size.trailDot`, `size.trailGap` | 4, 9 | The trail's dots, and how far apart they are |
| `size.stageIsle`, `size.stageCat` | 270, 92 | The one island over the card, and the cat on it |
| `size.stage`, `size.stageShortest` | 250, 104 | The room above the card; under 250 the island shrinks with it |
| `size.sun`, `size.sunSmall`, `size.sunResting` | 84, 72, 42 | The sun as the rest timer, where a short scene leaves it less room, and while no rest runs |
| `size.lockSun`, `size.lockCat` | 64, 58 | The Lock Screen's card: the sun, and the cat on its button |
| `size.islandSun`, `size.islandCat`, `size.islandTimer` | 52, 44, 42 | The Dynamic Island held open, and the countdown's room while it's closed |
| `size.skyIsle`, `size.skyButton` | 104, 124 wide | A small island in the sky, and its button with the name under it, `space.s` clear of the edge. `LiftStage` works out where everything in the scene goes |
| `size.dot`, `size.dotRing` | 9, 23 | A lift's dot in the top row, and the ring around the one you're on |
| `size.loadDrawing` | 48 | The plate, dumbbell, pin stack or paw print beside a lift you could swap to |
| `size.wheel`, `size.wheelRow` | 136, 44 | The plate, dumbbell or pin stack, and one weight on its wheel |
| `size.stackPlate`, `size.stackPinned`, `size.pinWidth` | 106, 118, 30 | A weight in the stack, the one the pin is in, and the pin |
| `size.paws`, `size.pawRow`, `size.pawRowOfFour` | 142 wide, 29 high, 23 | Five paw prints across; rows get lower once there are four |
| `size.pawsAlone`, `size.pawRowAlone` | 200, 36 | The same with no weight beside them |
| `size.numbers` | 166 | The least height of the weight and the reps, captions included |
| `size.padKey` | 48 high | A key of the number pad |
| `size.sceneCat`, `size.peekingCat` | 110, 116 | The cat on Home's steps, and over the edge of a tile |
| `size.stepMedallion` | 26 | The workout's letter on a reached step |
| `size.climbTile`, `size.nudgeTile`, `size.weightTile` | 152, 112, 148 | Home's tiles |
| `size.historyBead` | 18 on the chart and in Recent, down to 6 as the chart crowds; 24 for a final set in Recent | Ring 2.5 pt wide |
| `size.icon` | 20 | An icon in a button medallion, a row or a header |
| `size.dayChip`, `size.dayDot` | 50 at least, 5 | A day in the row you pick one from, and the dot under a day that has something |
| `size.emptyStateIcon` | 64 | A duotone icon beside an empty state's cat |
| `size.tabIcon` | 24 | An icon in the tab bar: regular, or fill for the selected tab |

## Buttons

A labelled button is a rounded rectangle (`radius.button`) that carries a small
medallion at its leading edge. The label sits left-aligned after it.

| Kind | Height | Fill | Medallion | Used for |
| --- | --- | --- | --- | --- |
| Main | 60 | `ink`, label `inkOnFill` | `overlayOnInk` with a `ringOnInk` track that sweeps in `inkOnFill`; shows the workout's letter; an arrow ends the button | Start a workout, start over, log a set, move to the next set |
| Secondary | 52 | `field` | `surface` with a `track` ring that sweeps in `accent`; a letter or an icon | Carry on, see a finished session |
| Toggle | 52 | none | As secondary; while on it fills with `accent`, its icon turns `inkOnFill` and the label `accentText` | The lighter week, a swap to keep |
| Small | 44 | `field`, label `accentText` | 36, a plus | Log body weight |

Pressing squashes the button (`jellyPress`); letting go wobbles it back
(`jellyRelease`) while the ring sweeps once (`ringSweep`) and the main button's
arrow nudges forward (`arrowNudge`). The motion is visual only: haptics still
follow the list below, so a plain tap stays silent.

Ruler labels sit every whole pound or kilogram, for body weight's 0.1 steps.

## Icons

One set: [Phosphor](https://phosphoricons.com) (MIT license). A single set keeps
stroke width, corners and drawing style the same on every screen; mixed sets are
a quick tell of an app assembled from parts. Variety comes from Phosphor's own
weights:

| Weight | Used for |
| --- | --- |
| Regular | Icons in buttons, rows and headers |
| Fill | The selected tab, and a toggle while it's on |
| Duotone | Larger icons in empty states, beside the cat |

Only the icons the app uses are added, as SVGs in the asset catalog drawn as
template images, with Phosphor's license notice. Views reach them through one
`Icon` type in the design system, never by file name, and color them with tokens:
`ink`, `inkSoft`, or `accentText` when selected. Apple's own controls, such as
the keyboard and the share sheet, keep their system icons. Hero art for
milestones comes with the mascot, drawn by hand.

SF Symbols was the alternative: built in and free, but it makes the app look like
every other iPhone app.

## Motion

Named animations, each with what it does when Reduce Motion is on. The three
springs (`snappy`, `gentle`, `sunrise`) cover most moments; the rest are
specific to one element.

| Token | What moves | Animation | With Reduce Motion |
| --- | --- | --- | --- |
| `snappy` | The ruler or the pin moves to a new value; a switch's pill glides | `.snappy(duration: 0.24)` | Jumps, no slide |
| `gentle` | The strip and the number pad appear | `.smooth(duration: 0.3)`, content rising 6 pt | Crossfade, no rise |
| `celebrate` | The sun pops as it turns Go | To 104.5% and back over 0.55 s, on bouncy springs | None |
| `sunrise` | The sun growing as a rest starts, and shrinking as it ends | `.bouncy(duration: 0.5)` | Appears at its size |
| `breathe` | A pulse around the next workout's bead on the history chart | 2.4 s loop: a ring grows to 2.2× while fading from 55% to clear | A still ring |
| `countdown` | Timer digits as they change | `.contentTransition(.numericText(countsDown: true))` | Plain swap |
| `drain` | The rest ring empties | Linear, one step a second | Unchanged: it is information |
| `hold` | Hold-to-finish fills | Linear over 1.2 s; on early release it eases back in 0.2 s | Unchanged: it shows the hold |
| `jellyPress` | A button, chip or history bead while it is held | Squashes to 104% wide × 92% tall in 0.1 s; beads to 108% × 88% | No squash |
| `jellyRelease` | The same on letting go | Keyframes over 0.6 s: 97% × 105% at 30%, 101.5% × 98.5% at 55%, then rest | None |
| `ringSweep` | A button's medallion ring after a tap | Draws a full circle in about 0.4 s, holds, clears at 0.55 s | None |
| `arrowNudge` | The main button's arrow after a tap | 7 pt forward and back over 0.45 s, a little overshoot | None |
| `climbDraw` | The history staircase as the screen opens | The line draws in over 1.2 s, ease-out; the fill rises 20 pt and fades in over 0.8 s | Shown whole |
| `calloutPop` | The session callout on the history chart | From 85% size and clear, 0.3 s with a little overshoot | Appears in place |
| `hop` | The cat hopping up to its new step on Home, which brightens as it lands | 0.6 s, 18 pt high, with a squash at each end | Crossfade, no hop |
| `bloom` | A new flower opening as the cat lands | `.bouncy(duration: 0.5, extraBounce: 0.1)` | Shown open |
| `grow` | A plant coming up on an island. After a workout, Today's new ones start one after another and are all up within a second | `.bouncy(duration: 0.65, extraBounce: 0.15)`, from its root | Appears |
| `glide` | Islands moving between the sky and the middle | `.spring(duration: 0.65, bounce: 0.15)` | Crossfade |
| `leap` | The cat, onto the island gliding in under it | 0.65 s, 54 pt high, a squash at each end | Stays put |
| `reveal`, `settle` | The numbers either side of a turning plate or dumbbell | In over 0.16 s, ease-out; out with `.bouncy(duration: 0.34)` | Shown and hidden at once |
| `thud` | A plate as its weight lands | 4 pt down and back, 0.38 s | None |
| `rock` | A dumbbell as its weight lands | 3.5° one way, 2° the other, 0.46 s | None |
| `blink` | The cat's eyes, about every 7 s | Closed and open again in 0.2 s | None |
| `slowBlink` | The cat's eyes when she's tapped | Shut over 0.35 s, held 0.4 s, open over 0.45 s | Unchanged: you asked |
| `roll` | The cat going onto her back, and getting up | `.bouncy(duration: 0.55, extraBounce: 0.08)`, 50° about the ground | Crossfade |
| `nod` | A flower that's asked | 9° one way and 5° the other over 0.6 s | None |
| `sniff` | The cat peeking over a page | Two bobs of 3 pt, every 1.7 s | None |
| `wave` | The cat's arm, twice, as Home opens on a hello | 8° back and 9° forward, 0.5 s each way | A still arm |
| `launch` | The icon's circle turning into the cat's eye, and the cat hopping back to its step | 1.48 s on one clock, beat by beat in `LaunchSequence.swift` and [the Home spec](specs/home.md#launch) | The mark holds 0.28 s, then crossfades |

## Haptics

A haptic marks something that happened to your training, never a plain tap. All
of them go through one haptics module.

| Moment | Feel | Starting point |
| --- | --- | --- |
| Set logged | One light, crisp tap | `.impact(flexibility: .rigid, intensity: 0.7)` |
| A weight passes one step, or the reps one paw print | A faint tick per step, like a dial's detent | `.selection` |
| A plate lands | One deep thud | Core Haptics: a tap at intensity 1, sharpness 0.1, over a 0.08 s rumble at 0.4 |
| A dumbbell lands | Two quick knocks, the second softer | Core Haptics: taps 0.09 s apart, 0.8 then 0.45, sharpness 0.4 |
| A pin lands | One sharp click | Core Haptics: a tap at intensity 0.8, sharpness 1 |
| Superset done | Two light taps, in place of the set-logged tap | Core Haptics: two taps 0.1 s apart at half strength |
| Rest over: the sun turns Go | A firm double tap | Core Haptics: two taps 0.12 s apart at full strength |
| A jog or a hold starts | Three taps, rising | Core Haptics: taps 0.12 s apart at 0.4, 0.7 and 1 |
| A walk starts or a hold ends | The same three, falling | Core Haptics: 1, 0.7 and 0.4 |
| Workout saved: the hold completes, or a run or the last hold ends | Success | `.success` |
| Milestone: the cat lands on the step that made the week or filled it, or the first one after a break | Success, once | `.success` |

One haptic isn't about training: the cat purring while she's
[petted](specs/easter-eggs.md#petting-the-cat). It's a flutter of soft taps 25 times a second
(Core Haptics, sharpness 0.12) that swells to 0.5 over a 1.15 s breath in and to 0.34 over a
0.95 s breath out, and it stops 2.5 s after your finger does.

A failed set gets the same tap as any other: the screen marks it calmly in
orange, and the phone doesn't scold.

A weight lands once, when it has stopped and your finger is off, and only if it
changed.

No haptic for scrolling, moving between screens or lifts, opening a set, reps left,
Skip, or typing.

Later phases add the rest of the vocabulary: a short celebration with the mascot
for a personal record, a soft tick for a checked pantry item, and a soft thud when a log
line can't be read.

## Sounds

The app is silent but for the two things you do without looking at it:
[a walk-run](specs/walk-run.md#the-cues), with the phone in a pocket, and
[a move you hold](specs/home-routine.md#the-routine), with the phone on the floor. Two
notes go up into a jog or a hold, two go down out of it, and three say that was the last.
They are made by `tools/make_run_notes.py`, so there is no recording to license. The
silent switch mutes them, and lifting has none.

## How these were chosen

The mockup used 22 color values; they became 17 tokens. The main button's fill
is the same color as the text (`ink`); the text on the main button and on a
picked chip is one token (`inkOnFill`).
Separate names for the same color would drift apart. The mockup's blue keyboard
focus ring is dropped, since iOS draws its own.

There is no separate "good" or "critical" color. `accent` already means progress
and `warn` means a failed set; nothing in the first version deletes anything, so
a critical red waits until a screen needs one.

Layers are separated by color steps and one shadow. An earlier plan to use thin
ink outlines was dropped because the locked mockup doesn't use them and reads
cleanly without.

Type started as SF Pro Rounded, picked during the mockups over SF Pro. Once the
screens were drawn it read as too plain, so six faces were tried on the locked
live session and Today: SF Pro Rounded, Gabarito, Rubik, Mona Sans, Funnel Display
and Recursive. Gabarito, Rubik and Mona Sans felt heavy and plain. Funnel and
Recursive went to a final round, each at every size and split by size. The Funnel
pair won: its quirky display letters give the big numbers character, Funnel Sans
keeps 11 to 13 point labels clear mid-set, and it adds about 50 KB where Recursive
adds about 290 KB. A system face under a custom one was turned down, since two
designers' letters side by side look pasted together. Left out before drawing:
Bricolage Grotesque (so common lately that it reads as a template), Fredoka and
Parkinsans (their digits change width), Familjen Grotesk (no heavy weight) and
Unbounded (numbers about 40% wider, more than the weight field can hold).

Three near-duplicate sizes were merged, too small
to see: 16 into 15, 11.5 into 12, and 9 into 10. Ruler labels lose the mockup's
80% fade and use `inkSoft` at full strength: faded, they sat right at the 4.5 : 1
line.

Corners are a field radius and the capsule, rather than the planned 6, 12 and
20: the live session has no 6 or 20 corners, and a token nothing uses is a guess.

The Today and history wireframes added the card radius and the buttons. Three
button styles were tried side by side: a key that sinks onto a green ledge, a
medallion button, and a soft square that squashes like jelly. The medallion looked
best and tied every button to the braid of the time; the jelly's press was folded into it so a
tap feels alive. The key and the plain jelly were turned down.
