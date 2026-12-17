# BHealthy

A small iPhone app for the gym. It loads a training plan, knows which workout
comes next, and makes logging a set a couple of taps with the phone resting on a
bench. Meal ideas built from what's already in the pantry come later.

## Where it stands

Planning. The look and the live-session screen are designed; written specs come
next. There's no app code yet, by design: each piece gets a spec before it gets
built.

## What the first version does

- Follows the plan's workouts in rotation (A, B, C), so a missed day never skips one
- Logs weight, reps and reps in reserve for every set, with last session's numbers
  shown as the target to beat
- Handles supersets and drop sets
- Starts a rest timer when a set is logged
- Works offline: no account, no ads, no analytics

## Later

- Heart rate, resting heart rate, steps and sleep from Apple Health
- A body-weight trend
- Meal suggestions from the pantry, ranked by a reproducible data pipeline that
  lives in this repo

## Sample plan

[`samples/sample-plan.md`](samples/sample-plan.md) is an invented three-day plan
in the format the importer will read. Real plans and workout logs stay on the
phone and never enter this repo.

## License

The code is MIT licensed; see [LICENSE](LICENSE). The mascot and other artwork
are not: all rights reserved.
