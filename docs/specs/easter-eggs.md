# Easter eggs

Small surprises for someone who looks: the cat can be petted, the garden remembers, and a
real first gets a laurel. Issue #91.

Four are described here. Two more aren't, on purpose, and their file says so before it says
anything else. All six keep the same rules:

- **None of them touches the log.** What they show is worked out from it, and nothing new is
  stored.
- **None is in the live session**, a run or the routine, and none makes a sound.
- **None rewards opening the app**, counts anything, or takes something away for a missed day.
- **Nothing is only here.** Each fact is somewhere plainer too, so missing one costs nothing.

## Petting the cat

On Home, wherever she stands.

| You | She |
| --- | --- |
| Tap her | Blinks slowly, about 1.2 s, which is how a cat says she trusts you. With her eyes already shut, asleep or cheering, she leans in instead |
| Stroke her | Shuts her eyes and purrs, once your finger has gone 60 points |
| Keep stroking | Rolls onto her back, after about 640 points: four strokes there and back |
| Stop | Stays as she is for 2.5 s, then gets up |

- **The purr is a haptic**, the only one that isn't about training: a flutter 25 times a second
  that swells on the breath in and is softer on the breath out. It lasts as long as your finger
  is on her, and 2.5 s more.
- **She doesn't roll over in the rain.** She's holding an umbrella.
- **The page still scrolls.** A finger that sets off sideways strokes her; one that sets off up
  or down scrolls, even from on top of her.
- With Reduce Motion she crossfades onto her back.

## Asking a flower

Tap a flower in the garden and it bends, and says what grew it: "Week of Nov 16", "Three
lifts". A gold one says the day and "The day you came back". It goes away after 3 s, or when
you tap somewhere else.

- This week's and last week's flowers say so instead of a date. A date has its
  year once it's 300 days back, not from New Year's Day on.
- They stand 14 points apart, closer than a fingertip, so a tap asks the nearest one. The cat
  stands in front of some of them until the week's first lift, and there a tap is hers.
- How long the break was isn't said, as nowhere on Home.

## The cat behind the page

Pull a page down past its top and it comes away from the sky behind it. She comes up over its
edge, leans toward your finger and sniffs at it, twice every 1.7 s. Let go and she's gone.

It's on the You tab and on Train's exercises. Home, Today and Train's sessions have her on
them already, and so has the You tab before there's a plan. She starts to show 28 points into
the pull, so an ordinary flick to the top never brings her out. With Reduce Motion she comes up
but doesn't lean or sniff.

## A laurel for a real first

Two things earn one, and each does it **once, ever**:

- **A 45 lb plate on each side**, on whichever lift loaded with plates gets there first;
- **no help**: an assist machine with its help turned off, such as the first pull-up of your own.

The cat wears it on Home from that workout until Sunday night, in every pose but on her back.
On the day itself, Home's line gives it to the lift: "Barbell back squat: your first 45 a side", and
the cat's hop comes with the milestone haptic.

- **One rep is enough.** A set short of its target is still the first time the weight moved.
- **It has to be climbed to.** If your first day with plates was already at 45 a side, there's
  no laurel, then or later: you had been there before, on a day the log can't know.
- With both in one week, the later one shows.
- It's worked out from the log each time, so deleting the session takes the laurel with it.
- When its week is over it goes, and nothing says so.

## In the code

**In `CoreEngine`:** a `Garden.Flower` carries the day or the week that earned it, and
`laurel(history:today:)` gives the first to wear today, if there is one.

**In `DesignTokens`:** `Petting` says what mood a length of stroking brings, `Peek` how much of
her shows for a pull and which way she leans, and `StepLayout` which flower a tap means and
where its note goes.

The stroke and the finger's place come from UIKit's pan recognizer, wrapped for SwiftUI.
SwiftUI's own drag takes the touch from the scroll view, or loses it to the scroll view, and
can't say "only sideways".

There is no migration. An older backup already holds everything these read.

## Accessibility

The scene stays one element that reads as a sentence, which now ends "The cat is wearing a
laurel" while she is. Petting and the flowers aren't offered to VoiceOver: the cat is
decoration, and each flower's week is in Train's sessions.

## Done when

- Engine tests cover the first plate, a second lift that gets there later, a first day already
  there, a pin that isn't a plate, a set with no reps, the help turned off, and two in a week.
- Token tests cover every flower found by a tap on it, and a cat who never shows more than the
  page has uncovered.
- In a simulator: a tap, a purr and a roll; a scroll that starts on the cat; each kind of
  flower; the peek on You and Train; the laurel in each mode.
- On the iPhone: how the purr feels, which a simulator can't say.

## How these were chosen

**A laurel for two firsts, not for every record.** A personal record comes most weeks at the
start, and a crown worn most weeks is a hat. A plate a side and a pull-up without help are the
two that people remember.

**Until Sunday, not for a day or until the next workout.** A day is easy to miss, and "until the
next workout" is two days or ten depending on life. Home already counts in weeks.

**On the cat, not on a shelf.** A page of badges was the other way to show it. It would need a
place to live, and would mostly show what's missing.

**Rejected:** a tap on a tree (ten flowers in one note is a list), a meow (a sound nobody asked
for, in a quiet room), and any surprise that has to be found on a certain day.
