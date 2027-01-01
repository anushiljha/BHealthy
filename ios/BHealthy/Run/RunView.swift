import CoreEngine
import DesignSystem
import DesignTokens
import Persistence
import SwiftUI
import UIKit

/// The walk-run (docs/specs/walk-run.md), over the tabs: what's next, the run itself,
/// how it felt, and the ones before.
struct RunView: View {
    @Environment(RunStore.self) private var runs
    @Environment(PlanStore.self) private var plans
    @Environment(TodayStore.self) private var today
    /// The stage picked by hand, from 0. Nil for the one that's next.
    @State private var picked: Int?
    @State private var isShowingPast = false

    private var plan: WalkRun? { plans.program?.walkRun }
    private var finished: [StoredRun] { today.snapshot?.runs ?? [] }
    private var logged: [LoggedRun] { finished.map(\.logged) }

    var body: some View {
        ZStack {
            SkyView(sky: .sunset, parts: [.gradient])
                .ignoresSafeArea()
            page
        }
        // Awake for the whole run, and only for that.
        .onChange(of: runs.underWay != nil, initial: true) { _, isRunning in
            UIApplication.shared.isIdleTimerDisabled = isRunning
        }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }

    @ViewBuilder
    private var page: some View {
        if let run = runs.underWay {
            RunGoing(
                run: run, cue: { plan?.cue(for: $0) }, isSilent: runs.isSilent, problem: runs.problem,
                back: { runs.close() },
                toggle: { run.clock.isPaused ? runs.resume() : runs.pause() },
                skip: { Task { await runs.skipPart() } },
                end: { Task { await runs.end() } },
                saveAgain: { Task { await runs.settle() } }
            )
        } else if let done = finished.first(where: { $0.id == runs.justDone }) {
            RunAfter(
                run: done, next: next(after: done), problem: runs.problem,
                setFeel: { feel in Task { await runs.setFeel(feel, of: done.id) } }, close: { runs.close() }
            )
        } else if isShowingPast, let plan, !finished.isEmpty {
            PastRuns(
                runs: finished.reversed(), words: RunWords(plan: plan), problem: runs.problem,
                back: { isShowingPast = false },
                setFeel: { feel, id in Task { await runs.setFeel(feel, of: id) } },
                remove: { id in Task { await runs.remove(id) } }
            )
        } else if let plan {
            let next = picked.map { plan.run(at: $0, after: logged, on: today.today) }
                ?? plan.nextRun(after: logged, on: today.today)
            RunBefore(
                next: next, words: RunWords(plan: plan), hasPast: !finished.isEmpty,
                back: { runs.close() }, showPast: { isShowingPast = true }, pick: { picked = $0 },
                start: {
                    picked = nil
                    Task { await runs.start(next.stage, in: plan) }
                }
            )
        } else {
            // The plan lost its running half while this was up.
            Color.clear.onAppear { runs.close() }
        }
    }

    /// What the run leads to, once it has an answer.
    private func next(after run: StoredRun) -> String? {
        guard let plan, run.logged.feel != nil else { return nil }
        return RunWords(plan: plan).after(run.logged, next: plan.nextRun(after: logged, on: today.today))
    }
}

/// Every page of a run: the island under the sun, and a card.
struct RunPage<Card: View>: View {
    let patches: [IsleView.Patch]
    let pose: Mascot.Pose
    /// How much of the run is behind you, which the sun shows.
    let share: Double
    let backLabel: String
    let back: () -> Void
    @ViewBuilder let card: Card

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                SkyButton(.back, backLabel, action: back)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, Space.s)
            .padding(.top, Space.s)
            VStack(spacing: -Radius.sheet) {
                RunScene(patches: patches, pose: pose, share: share)
                    .frame(minHeight: Sizes.stageShortest, maxHeight: .infinity)
                SheetCard {
                    VStack(alignment: .leading, spacing: Space.m) { card }
                }
            }
        }
        .swipesBack(back)
    }
}

private struct RunScene: View {
    let patches: [IsleView.Patch]
    let pose: Mascot.Pose
    let share: Double

    var body: some View {
        GeometryReader { proxy in
            let stage = LiftStage(width: proxy.size.width, height: proxy.size.height)
            let sun = SunPath.sun(at: share, width: proxy.size.width, height: proxy.size.height)
            ZStack(alignment: .bottom) {
                SkyView(sky: .sunset, parts: [.hills])
                SunView(width: Sizes.sunResting)
                    .position(x: sun.x, y: sun.y)
                IsleView(
                    patches: patches, width: stage.isleWidth(.middle), cat: pose,
                    catWidth: Sizes.stageCat * stage.scale
                )
                // The sleeping cat's Zs.
                .foregroundStyle(.ink)
                // The tip sits behind the card.
                .offset(y: Space.s)
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: Before

struct RunBefore: View {
    let next: NextRun
    let words: RunWords
    let hasPast: Bool
    let back: () -> Void
    let showPast: () -> Void
    let pick: (Int) -> Void
    let start: () -> Void

    var body: some View {
        RunPage(patches: RunIsle.bare(next.stage), pose: .idle, share: 0, backLabel: "Back to Today", back: back) {
            HStack {
                Text(words.place(next))
                    .typeStyle(TypeScale.callout)
                    .foregroundStyle(.inkSoft)
                Spacer(minLength: Space.s)
                if hasPast {
                    WordButton("Past runs", alignment: .trailing, action: showPast)
                }
            }
            .frame(minHeight: Sizes.touch)
            VStack(alignment: .leading, spacing: Space.xs) {
                Text(RunWords.rounds(next.stage))
                    .typeStyle(TypeScale.title)
                    .accessibilityAddTraits(.isHeader)
                Text(words.whole(next.stage))
                    .typeStyle(TypeScale.callout)
                    .foregroundStyle(.inkSoft)
            }
            .fixedSize(horizontal: false, vertical: true)
            if let caution = next.caution {
                Text(words.caution(caution))
                    .typeStyle(TypeScale.callout)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(Space.m)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(.field, in: RoundedRectangle(cornerRadius: Radius.field, style: .continuous))
            }
            HStack {
                step("Easier", to: next.index - 1, alignment: .leading)
                Spacer(minLength: Space.s)
                step("Harder", to: next.index + 1, alignment: .trailing)
            }
            Button("Start", action: start)
                .medallion(.main, .icon(.run))
                .padding(.bottom, Space.l)
        }
    }

    private func step(_ title: String, to index: Int, alignment: Alignment) -> some View {
        let isThere = words.plan.stages.indices.contains(index)
        return WordButton(title, color: isThere ? .accentText : .inkSoft, alignment: alignment) { pick(index) }
            .disabled(!isThere)
            .accessibilityHint(isThere ? words.stage(index) : "")
    }
}

// MARK: During

struct RunGoing: View {
    let run: RunStore.UnderWay
    let cue: (RunPart.Kind) -> String?
    let isSilent: Bool
    let problem: String?
    let back: () -> Void
    let toggle: () -> Void
    let skip: () -> Void
    let end: () -> Void
    let saveAgain: () -> Void

    private var timeline: RunTimeline { run.timeline }

    var body: some View {
        // Each tick falls on one of the run's own seconds, so the digits never stutter.
        // Paused, nothing moves.
        TimelineView(.periodic(from: secondsStart, by: run.clock.isPaused ? 3600 : 1)) { context in
            // Just past the tick, so a part's last second isn't shown as 0:00.
            page(at: context.date.seconds + 0.05)
        }
        .task(id: run.clock) { await playChanges() }
    }

    /// When the run would have started had it never been paused or skipped.
    private var secondsStart: Date {
        guard let end = run.clock.end(of: timeline) else { return run.startedAt }
        return Date(timeIntervalSinceReferenceDate: end - Double(timeline.seconds))
    }

    private func page(at now: Double) -> some View {
        let position = run.clock.position(at: now, in: timeline)
        let index = timeline.index(at: position)
        return RunPage(
            patches: RunIsle.patches(run, at: now), pose: index == nil ? .waving : .idle,
            share: position / Double(max(1, timeline.seconds)),
            backLabel: "Back to Today, the run goes on", back: back
        ) {
            if let index {
                part(timeline.parts[index], next: timeline.parts.dropFirst(index + 1).first, at: position)
            } else {
                saving
            }
        }
    }

    @ViewBuilder
    private func part(_ part: RunPart, next: RunPart?, at position: Double) -> some View {
        HStack {
            Text(RunWords.round(part, of: run.stage.rounds) ?? RunWords.rounds(run.stage))
                .typeStyle(TypeScale.callout)
                .foregroundStyle(.inkSoft)
            Spacer(minLength: Space.s)
            WordButton("Skip", alignment: .trailing, action: skip)
                .accessibilityLabel("Skip to the next part")
        }
        VStack(alignment: .leading, spacing: 0) {
            Text(RunWords.name(part.kind))
                .typeStyle(TypeScale.display)
                .accessibilityAddTraits(.isHeader)
            timeLeft(Int((Double(part.end) - position).rounded(.up)))
            Text(RunWords.then(next))
                .typeStyle(TypeScale.headline)
        }
        if let line = cue(part.kind) {
            Text(line)
                .typeStyle(TypeScale.callout)
                .foregroundStyle(.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
        if isSilent {
            Text("Notifications are off for BHealthy, so nothing will sound. Keep the screen in view.")
                .typeStyle(TypeScale.callout)
                .foregroundStyle(.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
        if let problem {
            Text(problem)
                .typeStyle(TypeScale.callout)
                .foregroundStyle(.warn)
                .fixedSize(horizontal: false, vertical: true)
        }
        Button(run.clock.isPaused ? "Resume" : "Pause", action: toggle)
            .medallion(.main, .icon(run.clock.isPaused ? .resume : .pause), trailing: part.kind == .jog ? .run : .walk)
        HoldButton("Hold to end", kind: .compact, action: end)
            .frame(maxWidth: .infinity)
            .padding(.bottom, Space.l)
    }

    private func timeLeft(_ seconds: Int) -> some View {
        Text(SessionWords.clock(seconds))
            .typeStyle(TypeScale.runTimer)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .foregroundStyle(run.clock.isPaused ? .inkSoft : .ink)
            .accessibilityLabel(
                Duration.seconds(seconds).formatted(.units(allowed: [.minutes, .seconds], width: .wide)) + " left"
            )
            .accessibilityAddTraits(.updatesFrequently)
    }

    /// The moment between the end and the question, or longer if it didn't save.
    @ViewBuilder
    private var saving: some View {
        Text("That's your run")
            .typeStyle(TypeScale.display)
            .accessibilityAddTraits(.isHeader)
        if let problem {
            Text(problem)
                .typeStyle(TypeScale.callout)
                .foregroundStyle(.warn)
                .fixedSize(horizontal: false, vertical: true)
            Button("Try again", action: saveAgain)
                .medallion(.main, .icon(.restart))
                .padding(.bottom, Space.l)
        }
    }

    /// Plays each change's haptic while the run is on the screen. The notes come from
    /// the alerts.
    private func playChanges() async {
        while let change = run.clock.changes(at: Date.now.seconds, in: timeline).first {
            let due = Date.now.seconds + change.after
            // A hair past it, so the change is behind when the loop looks again.
            guard (try? await Task.sleep(for: .seconds(change.after + 0.02))) != nil else { return }
            // Not for one that passed while the app was away.
            let isOnTime = Date.now.seconds - due < 1
            guard isOnTime else { continue }
            switch change.part?.kind {
            case .jog: Haptics.play(.jogStarts)
            case .warmup, .walk, .cooldown: Haptics.play(.walkStarts)
            case nil: Haptics.play(.workoutSaved)
            }
        }
    }
}

// MARK: After

struct RunAfter: View {
    let run: StoredRun
    /// What the answer means for the next run. Nil until there's one.
    let next: String?
    let problem: String?
    let setFeel: (RunFeel) -> Void
    let close: () -> Void

    var body: some View {
        RunPage(
            patches: RunIsle.patches(run.logged), pose: run.logged.feel == .hurt ? .idle : .cheering, share: 1,
            backLabel: "Back to Today", back: close
        ) {
            VStack(alignment: .leading, spacing: Space.xs) {
                Text(RunWords.jogging(run.logged))
                    .typeStyle(TypeScale.display)
                    .accessibilityAddTraits(.isHeader)
                Text("\(RunWords.length(run.seconds)) in all")
                    .typeStyle(TypeScale.callout)
                    .foregroundStyle(.inkSoft)
            }
            .padding(.top, Space.m)
            Text("How did it feel?")
                .typeStyle(TypeScale.headline)
                .padding(.top, Space.s)
            FeelSwitch(feel: run.logged.feel, setFeel: setFeel)
            // Its line is kept free, so the button holds still.
            Text(next ?? " ")
                .typeStyle(TypeScale.callout)
                .foregroundStyle(.inkSoft)
                .accessibilityHidden(next == nil)
            if let problem {
                Text(problem)
                    .typeStyle(TypeScale.callout)
                    .foregroundStyle(.warn)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Button("Done", action: close)
                .medallion(.main, .icon(.logSet))
                .padding(.bottom, Space.l)
        }
    }
}

/// Fine, Hard or It hurt, with none picked to start with.
private struct FeelSwitch: View {
    let feel: RunFeel?
    let setFeel: (RunFeel) -> Void

    var body: some View {
        SegmentedSwitch(
            "How did it feel?", selection: feel, options: RunFeel.allCases.map { $0 as RunFeel? },
            title: { $0.map { RunWords.feel($0) } ?? "" },
            onSelect: { if let feel = $0 { setFeel(feel) } }
        )
    }
}

// MARK: Past runs

struct PastRuns: View {
    /// Newest first.
    let runs: [StoredRun]
    let words: RunWords
    let problem: String?
    let back: () -> Void
    let setFeel: (RunFeel, Int64) -> Void
    let remove: (Int64) -> Void

    @State private var opened: Int64?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        RunPage(
            patches: runs.first.map { RunIsle.patches($0.logged) } ?? [], pose: .idle, share: 0.5,
            backLabel: "Back to the next run", back: back
        ) {
            Text("Past runs")
                .typeStyle(TypeScale.title)
                .accessibilityAddTraits(.isHeader)
                .padding(.top, Space.m)
            if let problem {
                Text(problem)
                    .typeStyle(TypeScale.callout)
                    .foregroundStyle(.warn)
            }
            LazyVStack(alignment: .leading, spacing: 0) {
                ForEach(runs) { run in
                    if run.id != runs.first?.id {
                        Rectangle().fill(.field).frame(height: 1)
                    }
                    row(run)
                }
            }
            .padding(.bottom, Space.l)
        }
    }

    @ViewBuilder
    private func row(_ run: StoredRun) -> some View {
        let isOpen = opened == run.id
        Button {
            withAnimation(Motion.allowed(Motion.snappy, reduceMotion: reduceMotion)) { opened = isOpen ? nil : run.id }
        } label: {
            VStack(alignment: .leading, spacing: Space.xxs) {
                Text(words.date(run.logged))
                    .typeStyle(TypeScale.body)
                    .foregroundStyle(.ink)
                Text(words.line(run.logged))
                    .typeStyle(TypeScale.callout)
                    .foregroundStyle(.inkSoft)
                    .multilineTextAlignment(.leading)
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.vertical, Space.s)
            .frame(maxWidth: .infinity, minHeight: Sizes.todayRow, alignment: .leading)
        }
        .buttonStyle(JellyButtonStyle())
        .accessibilityHint(isOpen ? "Closes its choices" : "Change how it felt, or remove it")
        if isOpen {
            VStack(spacing: Space.s) {
                FeelSwitch(feel: run.logged.feel) { setFeel($0, run.id) }
                HoldButton("Hold to remove", kind: .compact) { remove(run.id) }
            }
            .padding(.bottom, Space.m)
        }
    }
}
