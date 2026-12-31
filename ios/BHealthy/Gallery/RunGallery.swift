#if DEBUG
import CoreEngine
import DesignSystem
import DesignTokens
import Persistence
import SwiftUI

/// Every page of a walk-run, in both modes and at a large text size, on the sample
/// plan. The runs under way really tick, but nothing is saved. Debug builds only.
struct RunGallery: View {
    @State private var isDark = false
    @State private var isLarge = false
    private let plan = Self.samplePlan

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: Space.xxl) {
                VStack(alignment: .leading, spacing: Space.m) {
                    Text("Walk-run")
                        .typeStyle(TypeScale.title)
                    SegmentedSwitch(
                        "Mode", selection: isDark, options: [false, true],
                        title: { $0 ? "Dark" : "Light" }, onSelect: { isDark = $0 }
                    )
                    SegmentedSwitch(
                        "Text", selection: isLarge, options: [false, true],
                        title: { $0 ? "Larger text" : "Your text size" }, onSelect: { isLarge = $0 }
                    )
                }
                .padding(.horizontal, Space.inset)
                if let plan { examples(plan) }
            }
            .padding(.vertical, Space.xl)
        }
        .background(.page)
        .environment(\.colorScheme, isDark ? .dark : .light)
    }

    @ViewBuilder
    private func examples(_ plan: WalkRun) -> some View {
        let first = plan.stages[0], last = plan.stages[plan.stages.count - 1]
        example("On Today") {
            VStack(spacing: Space.m) {
                SideIsleRow(glance: glance(plan, []), open: {})
                SideIsleRow(glance: glance(plan, [], underWay: going(first, in: plan, for: 420)), open: {})
                SideIsleRow(glance: glance(plan, [logged(first, daysAgo: 0)]), open: {})
            }
            .padding(Space.inset)
            .background(.sheet)
        }
        page("Before the first") { before(plan, []) }
        page("Before, a day after one that hurt") { before(plan, [logged(plan.stages[2], daysAgo: 1, .hurt)]) }
        page("Warm-up") { during(plan, going(first, in: plan, for: 100)) }
        page("Jog") { during(plan, going(first, in: plan, for: 480)) }
        page("Walk, notifications off") { during(plan, going(first, in: plan, for: 540), isSilent: true) }
        page("Paused, a jog skipped") { during(plan, paused(first, in: plan)) }
        page("No breaks") { during(plan, going(last, in: plan, for: 900)) }
        page("Just over") { after(plan, logged(first, daysAgo: 0, nil)) }
        page("Answered") { after(plan, logged(first, daysAgo: 0, .manageable)) }
        page("Past runs") {
            PastRuns(
                runs: [
                    stored(3, logged(plan.stages[1], daysAgo: 1, .hurt)), stored(2, logged(first, daysAgo: 4, .hard)),
                    stored(1, logged(first, daysAgo: 8, nil)),
                ],
                words: RunWords(plan: plan), problem: nil, back: {}, setFeel: { _, _ in }, remove: { _ in }
            )
        }
    }

    private func example(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: Space.s) {
            CardTag(title)
                .padding(.horizontal, Space.inset)
            if isLarge {
                content().dynamicTypeSize(.accessibility2)
            } else {
                content()
            }
        }
    }

    /// A page at about a phone's height.
    private func page(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        example(title) {
            ZStack {
                SkyView(sky: .sunset, parts: [.gradient])
                content()
            }
            .frame(height: 760)
            .clipped()
        }
    }

    // MARK: Pages

    private func before(_ plan: WalkRun, _ runs: [LoggedRun]) -> some View {
        RunBefore(
            next: plan.nextRun(after: runs, on: today), words: RunWords(plan: plan), hasPast: !runs.isEmpty,
            back: {}, showPast: {}, pick: { _ in }, start: {}
        )
    }

    private func during(_ plan: WalkRun, _ run: RunStore.UnderWay, isSilent: Bool = false) -> some View {
        RunGoing(
            run: run, cue: { plan.cue(for: $0) }, isSilent: isSilent, problem: nil,
            back: {}, toggle: {}, skip: {}, end: {}, saveAgain: {}
        )
    }

    private func after(_ plan: WalkRun, _ run: LoggedRun) -> some View {
        RunAfter(
            run: stored(1, run),
            next: run.feel == nil ? nil : RunWords(plan: plan).after(run, next: plan.nextRun(after: [run], on: today)),
            problem: nil, setFeel: { _ in }, close: {}
        )
    }

    // MARK: Made-up runs

    private var today: Day { Day.on(.now) }

    private func logged(_ stage: RunStage, daysAgo: Int, _ feel: RunFeel? = .manageable) -> LoggedRun {
        LoggedRun(day: today.adding(days: -daysAgo), stage: stage, joggedSeconds: stage.jogging, feel: feel)
    }

    private func stored(_ id: Int64, _ run: LoggedRun) -> StoredRun {
        StoredRun(id: id, logged: run, seconds: 1530, startedAt: .now, finishedAt: .now)
    }

    private func going(_ stage: RunStage, in plan: WalkRun, for seconds: Double) -> RunStore.UnderWay {
        RunStore.UnderWay(stage, in: plan, startingAt: .now - seconds)
    }

    /// Paused in the second walk, with the first jog skipped.
    private func paused(_ stage: RunStage, in plan: WalkRun) -> RunStore.UnderWay {
        var run = going(stage, in: plan, for: 0)
        let start = run.startedAt.seconds
        run.clock.skipPart(at: start, in: run.timeline)
        run.clock.skipPart(at: start, in: run.timeline)
        run.clock.pause(at: start + 250, in: run.timeline)
        return run
    }

    private func glance(_ plan: WalkRun, _ runs: [LoggedRun], underWay: RunStore.UnderWay? = nil) -> IsleGlance {
        IsleGlance(plan: plan, runs: runs, underWay: underWay, today: today, now: Date.now.seconds)
    }

    private static let samplePlan: WalkRun? = {
        guard let url = Bundle.main.url(forResource: "sample-plan", withExtension: "json"),
              let data = try? Data(contentsOf: url)
        else { return nil }
        return try? Program.decode(from: data).walkRun
    }()
}
#endif
