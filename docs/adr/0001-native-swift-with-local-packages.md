# 1. Native Swift, with logic in local packages

Decided December 17, 2026.

## Context

BHealthy is an iPhone-only app that leans on Apple frameworks: HealthKit for
Watch data, Core Haptics, Live Activities for the rest timer, and smooth
animation at 120 Hz. Most of the work happens on a Windows PC; the Mac only
builds and installs the app. The rules engine is the first code to write, so the
language had to be settled first.

## Decision

- **Native Swift and SwiftUI**, targeting iOS 26.
- **Swift 6 language mode**, with strict concurrency checking.
- **A thin app target over local Swift packages.** Logic that needs no iPhone,
  starting with `Packages/CoreEngine`, imports nothing Apple-only, so it builds
  and tests on Windows, on Linux in CI and on the Mac.
- **Swift Testing** for package tests.

Persistence, animation and the other proposed stack rows are decided in their
own slices.

## Alternatives

- **React Native with Expo:** reaches HealthKit and Live Activities only
  through native modules, and adds a JavaScript runtime to launch and memory.
- **Flutter:** the same native-module problem, and its own rendering instead of
  Apple's controls.
- **Kotlin Multiplatform with a SwiftUI front end:** built for sharing code with
  Android, which this app doesn't need.
- **Swift 5 language mode:** fewer compiler complaints, but data races would
  surface as crashes at the gym instead of errors at build time.
- **One app target with no packages:** simpler at first, but every test would
  need the Mac.

## Consequences

- Package tests run on the Windows PC with the Swift toolchain for Windows, and
  in CI on Linux, so most work never waits for the Mac.
- Anything Apple-only, such as HealthKit, stays out of `CoreEngine` and behind
  its own package.
- The app itself can only be built on the Mac with Xcode.
