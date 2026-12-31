# BHealthy

A small iPhone app for the gym. It loads a training plan, knows which workout
comes next, and makes logging a set a couple of taps with the phone resting on a
bench. Meal ideas built from what's already in the pantry come later.

## Where it stands

Early building. The first version is specified in [v0.1](docs/specs/v0.1.md),
its screens are designed, the design tokens and the plan format are written up,
and the [rules engine](docs/specs/rules-engine.md), which picks the next workout
and the next weight, is in `Packages/CoreEngine` with its tests, beside the plan
check that every imported file passes. The iPhone app has its three tabs and
imports a plan from Files into the database in `Packages/Persistence`, whose
tables are drawn in [the schema](docs/SCHEMA.md); the workout screens come next.
The design system in `Packages/DesignSystem` has its own page under You, in
debug builds. Each piece gets a spec before it gets built.

## What the first version does

- Follows the plan's workouts in rotation (A, B, C), so a missed day never skips one
- Logs weight, reps and reps in reserve for every set, with last session's numbers
  shown as the target to beat
- Handles supersets and drop sets
- Starts a rest timer when a set is logged, with a notification when rest ends
- Shows the rest and the next set on the Lock Screen, where one button logs it
- Coaches a beginner's [walk-run](docs/specs/walk-run.md), with two notes at every change
  between jogging and walking
- Walks you through a short [home routine](docs/specs/home-routine.md) and times its holds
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

All of them run on every pull request. The rules engine and the design tokens
need Swift 6 and build on macOS, Linux or Windows; the plan validator needs
Python 3.12. The database package and the app build on a Mac with Xcode 26 or
later.

```
swift test --package-path Packages/CoreEngine
swift test --package-path Packages/DesignSystem

pip install -r tools/requirements.txt
python -m pytest tools
```

The meal data has its own setup, in [`ml/`](ml/README.md).

On a Mac:

```
swift test --package-path Packages/Persistence
xcodebuild build -project ios/BHealthy.xcodeproj -scheme BHealthy \
  -destination "generic/platform=iOS Simulator" CODE_SIGNING_ALLOWED=NO
```

## Updating the plan from a computer

`python tools/publish_plan.py plan.json <folder>` checks a plan, says what it
changes and puts it in a folder of its own. Serve that folder at a private `https`
address: `tailscale serve --bg --set-path /plan <folder>` puts it at
`/plan/plan.json`, for your own devices only. Give the app that address under
**Import your plan**, or later under Automatic updates on the You tab, and it picks
up each new plan when it opens. [The spec](docs/specs/plan-updates.md) has the
details.

## Backing up to a computer

`python tools/receive_backups.py <folder> --login <you>` waits for copies of the
log and keeps every one. It listens on the computer itself only;
`tailscale serve --bg --set-path /backups http://127.0.0.1:8765` lets your own
devices reach it, and it answers only your Tailscale login. Pick a private folder
outside the repo that no cloud service syncs. In the app, give the address, ending in
`/backups/`, under Automatic backups on the You tab.
[The spec](docs/specs/automatic-backups.md) has the details.

## Running the app on an iPhone

1. Sign in to Xcode with your Apple account (Settings, then Accounts).
2. Open `ios/BHealthy.xcodeproj`. Under the BHealthy target's Signing &
   Capabilities, pick your team, then copy the `DEVELOPMENT_TEAM` value Xcode
   wrote into `ios/BHealthy.xcodeproj/project.pbxproj`.
3. Put it in a new file, `ios/Config/Local.xcconfig`, as
   `DEVELOPMENT_TEAM = <your team ID>`, and undo Xcode's change with
   `git checkout ios/BHealthy.xcodeproj`. The file stays out of git.
4. Pick your iPhone as the destination and run.
5. Tap **Import your plan** and give its address on your computer (see above), or
   send the file to the phone (Drive, email or AirDrop), save it to Files and tap
   **Choose a file instead**. **Try the sample plan** loads the one in `samples/`.

The project's source folders are synchronized, so a new Swift file needs no change to
the project: `ios/BHealthy/` is the app, `ios/BHealthyWidgets/` the extension that
draws the Lock Screen, and `ios/Common/` belongs to both.

## Fonts, icons and the database library

[Funnel Display and Funnel Sans](https://github.com/Dicotype/Funnel) ship under
the SIL Open Font License, as static cuts of the variable fonts; the license is
in `Packages/DesignSystem/Sources/DesignSystem/Fonts/`. Icons are from
[Phosphor](https://phosphoricons.com) and the database runs on
[GRDB](https://github.com/groue/GRDB.swift), both under the MIT license, kept in
`ios/BHealthy/Licenses/`. The app shows all three under You → About → Licenses.

## License

The code is MIT licensed; see [LICENSE](LICENSE). The mascot and other artwork
are not: all rights reserved.
