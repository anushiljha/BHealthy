# BHealthy

A small iPhone app for the gym. It loads a training plan, knows which workout
comes next, and makes logging a set a couple of taps with the phone resting on a
bench. Meal ideas built from what's already in the pantry come later.

## Where it stands

Early building. The first version is specified in [v0.1](docs/specs/v0.1.md),
its screens are designed, the design tokens and the plan format are written up,
and the [rules engine](docs/specs/rules-engine.md), which picks the next workout
and the next weight, is in `Packages/CoreEngine` with its tests. There are no
screens yet: each piece gets a spec before it gets built.

## What the first version does

- Follows the plan's workouts in rotation (A, B, C), so a missed day never skips one
- Logs weight, reps and reps in reserve for every set, with last session's numbers
  shown as the target to beat
- Handles supersets and drop sets
- Starts a rest timer when a set is logged, with a notification when rest ends
- Shows each exercise's climb at a glance
- Works offline: no account, no ads, no analytics, plus a backup file you keep

## Later

- Heart rate, resting heart rate, steps and sleep from Apple Health
- A body-weight trend
- Meal suggestions from the pantry, ranked by a reproducible data pipeline that
  lives in this repo

## Sample plan

[`samples/sample-plan.json`](samples/sample-plan.json) is an invented three-day
plan in the format the importer reads, described in the
[program spec](docs/specs/program-spec.md);
[`sample-plan.md`](samples/sample-plan.md) is the same plan to read. Real plans
and workout logs stay on the phone and never enter this repo.

## Running the checks

Both run on every pull request. The rules engine needs Swift 6 and builds on
macOS, Linux or Windows; the plan validator needs Python 3.12.

```
swift test --package-path Packages/CoreEngine

pip install -r tools/requirements.txt
python -m pytest tools
```

## License

The code is MIT licensed; see [LICENSE](LICENSE). The mascot and other artwork
are not: all rights reserved.
