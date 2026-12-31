import CoreEngine
import DesignSystem
import DesignTokens
import Persistence
import SwiftUI
import UIKit

/// The home routine (docs/specs/home-routine.md), over the tabs: one move at a time.
struct RoutineView: View {
    @Environment(RoutineStore.self) private var routines
    @Environment(PlanStore.self) private var plans

    var body: some View {
        ZStack {
            SkyView(sky: .sunset, parts: [.gradient])
                .ignoresSafeArea()
            page
        }
        // Awake while there are moves left: a hold has nobody to tap the screen.
        .onChange(of: routines.underWay != nil, initial: true) { _, isRunning in
            UIApplication.shared.isIdleTimerDisabled = isRunning
        }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }

    @ViewBuilder
    private var page: some View {
        if let run = routines.underWay?.run, let routine = plans.program?.routine {
            if let index = run.move, routine.moves.indices.contains(index) {
                RoutineMovePage(
                    routine: routine, run: run, index: index, back: { routines.close() },
                    pass: { done in Task { await routines.pass(done: done) } },
                    skipRest: { Task { await routines.skipRest() } }
                )
            } else {
                RoutineUnsavedPage(
                    run: run, problem: routines.problem, back: { routines.close() },
                    saveAgain: { Task { await routines.finish() } }
                )
            }
        } else if let done = routines.doneToday {
            RoutineDonePage(
                done: done, problem: routines.problem, back: { routines.close() }, again: { routines.start() },
                remove: { Task { await routines.remove(done.id) } }
            )
        } else {
            Color.clear
        }
    }
}

struct RoutineMovePage: View {
    let routine: Routine
    let run: RoutineRun
    let index: Int
    let back: () -> Void
    let pass: (Bool) -> Void
    let skipRest: () -> Void

    var body: some View {
        RunPage(
            patches: RoutineIsle.patches(run), pose: .idle, share: Double(index) / Double(max(1, run.moves)),
            backLabel: "Back to Today", back: back
        ) {
            MoveCard(
                move: routine.moves[index], index: index, count: run.moves, pass: pass, skipRest: skipRest
            )
            // A new move starts with its timer at rest.
            .id(index)
        }
    }
}

private struct MoveCard: View {
    let move: RoutineMove
    let index: Int
    let count: Int
    let pass: (Bool) -> Void
    let skipRest: () -> Void

    /// When the timer for a hold was started.
    @State private var startedAt: Date?

    var body: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            HStack {
                Text("Move \(index + 1) of \(count)")
                    .typeStyle(TypeScale.callout)
                    .foregroundStyle(.inkSoft)
                Spacer(minLength: Space.s)
                WordButton("Skip", alignment: .trailing) { pass(false) }
                    .accessibilityLabel("Skip this move")
            }
            Text(move.name)
                .typeStyle(TypeScale.title)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if let hold = move.hold, let startedAt {
                HoldClock(hold: hold, startedAt: startedAt)
            } else if let dose = move.dose {
                Text(dose)
                    .typeStyle(TypeScale.numberTyping)
                    .lineLimit(2)
                    .minimumScaleFactor(0.5)
            }
            // Two lines' room even when the cue is short, so the card holds still.
            Text(move.cue ?? "")
                .typeStyle(TypeScale.callout)
                .foregroundStyle(.inkSoft)
                .lineLimit(2, reservesSpace: true)
            if move.hold != nil, startedAt == nil {
                Button("Start the timer") { startedAt = .now }
                    .medallion(.main, .icon(.rest))
            } else {
                Button("Done") { pass(true) }
                    .medallion(.main, .letter("\(index + 1)"), trailing: .logSet)
            }
            HStack {
                if move.hold != nil, startedAt == nil {
                    WordButton("Done without it", color: .inkSoft, alignment: .leading) { pass(true) }
                }
                Spacer(minLength: Space.s)
                WordButton("Skip the rest", color: .inkSoft, alignment: .trailing, action: skipRest)
            }
        }
    }
}

/// The time left in a hold, or before it.
private struct HoldClock: View {
    let hold: Hold
    let startedAt: Date

    var body: some View {
        // Each tick falls on one of the timer's own seconds.
        TimelineView(.periodic(from: startedAt, by: 1)) { context in
            let step = hold.step(at: context.date.timeIntervalSince(startedAt) + 0.05)
            VStack(alignment: .leading, spacing: 0) {
                Text(RoutineWords.hold(step, of: hold.times))
                    .typeStyle(TypeScale.headline)
                Text(SessionWords.clock(secondsLeft(step)))
                    .typeStyle(TypeScale.runTimer)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .foregroundStyle(isHolding(step) ? .ink : .inkSoft)
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.updatesFrequently)
        }
        .task { await playChanges() }
    }

    private func secondsLeft(_ step: Hold.Step) -> Int {
        switch step {
        case .settle(_, let left), .hold(_, let left): left
        case .over: 0
        }
    }

    private func isHolding(_ step: Hold.Step) -> Bool {
        if case .hold = step { true } else { false }
    }

    private func playChanges() async {
        for (place, change) in hold.changes.enumerated() {
            let wait = change - Date.now.timeIntervalSince(startedAt)
            // Passed while the app was away.
            guard wait > -1 else { continue }
            guard (try? await Task.sleep(for: .seconds(max(0, wait)))) != nil else { return }
            if place.isMultiple(of: 2) {
                ChangeSound.starts.play()
                Haptics.play(.jogStarts)
            } else if place == hold.changes.count - 1 {
                ChangeSound.allOver.play()
                Haptics.play(.workoutSaved)
            } else {
                ChangeSound.ends.play()
                Haptics.play(.walkStarts)
            }
        }
    }
}

struct RoutineDonePage: View {
    let done: StoredRoutine
    let problem: String?
    let back: () -> Void
    let again: () -> Void
    let remove: () -> Void

    var body: some View {
        RunPage(patches: RoutineIsle.patches(done), pose: .cheering, share: 1, backLabel: "Back to Today", back: back) {
            VStack(alignment: .leading, spacing: Space.xs) {
                Text("Done for today")
                    .typeStyle(TypeScale.display)
                    .accessibilityAddTraits(.isHeader)
                Text(RoutineWords.moves(done))
                    .typeStyle(TypeScale.callout)
                    .foregroundStyle(.inkSoft)
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, Space.m)
            if let problem {
                Text(problem)
                    .typeStyle(TypeScale.callout)
                    .foregroundStyle(.warn)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Button("Back to Today", action: back)
                .medallion(.main, .icon(.logSet))
            HStack {
                WordButton("Do it again", color: .accentText, alignment: .leading, action: again)
                Spacer(minLength: Space.s)
                HoldButton("Hold to remove", kind: .compact, action: remove)
            }
            .padding(.bottom, Space.l)
        }
    }
}

/// Every move is behind you, and saving takes a moment, or didn't work.
struct RoutineUnsavedPage: View {
    let run: RoutineRun
    let problem: String?
    let back: () -> Void
    let saveAgain: () -> Void

    var body: some View {
        RunPage(patches: RoutineIsle.patches(run), pose: .idle, share: 1, backLabel: "Back to Today", back: back) {
            if let problem {
                Text(problem)
                    .typeStyle(TypeScale.callout)
                    .foregroundStyle(.warn)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, Space.m)
                Button("Try again", action: saveAgain)
                    .medallion(.main, .icon(.restart))
                    .padding(.bottom, Space.l)
            }
        }
    }
}
