#if DEBUG
import CoreEngine
import DesignSystem
import DesignTokens
import Persistence
import SwiftUI

/// Every page of the home routine, in both modes and at a large text size, on the
/// sample plan. Nothing is saved. Debug builds only.
struct RoutineGallery: View {
    @State private var isDark = false
    @State private var isLarge = false
    private let routine = Self.sampleRoutine

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: Space.xxl) {
                VStack(alignment: .leading, spacing: Space.m) {
                    Text("Home routine")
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
                if let routine { examples(routine) }
            }
            .padding(.vertical, Space.xl)
        }
        .background(.page)
        .environment(\.colorScheme, isDark ? .dark : .light)
    }

    @ViewBuilder
    private func examples(_ routine: Routine) -> some View {
        let count = routine.moves.count
        let before = StoredRoutine(id: 1, day: today.adding(days: -3), moves: count, movesDone: count)
        let done = StoredRoutine(id: 2, day: today, moves: count, movesDone: count - 1)
        example("On Today") {
            VStack(spacing: Space.m) {
                SideIsleRow(glance: IsleGlance(routine: routine, underWay: nil, last: before, today: today), open: {})
                SideIsleRow(
                    glance: IsleGlance(routine: routine, underWay: run([true, false], of: count), last: before, today: today),
                    open: {}
                )
                SideIsleRow(glance: IsleGlance(routine: routine, underWay: nil, last: done, today: today), open: {})
            }
            .padding(Space.inset)
            .background(.sheet)
        }
        page("A move") { move(routine, [true]) }
        page("A hold, with its timer") { move(routine, [true, false]) }
        page("Done") {
            RoutineDonePage(done: done, problem: nil, back: {}, again: {}, remove: {})
        }
        page("Not saved") {
            RoutineUnsavedPage(
                run: run(Array(repeating: true, count: count), of: count), problem: "The routine didn't save: disk full",
                back: {}, saveAgain: {}
            )
        }
    }

    private func move(_ routine: Routine, _ passed: [Bool]) -> some View {
        RoutineMovePage(
            routine: routine, run: run(passed, of: routine.moves.count), index: passed.count,
            back: {}, pass: { _ in }, skipRest: {}
        )
    }

    private func run(_ passed: [Bool], of count: Int) -> RoutineRun {
        var run = RoutineRun(moves: count)
        for done in passed { run.pass(done: done) }
        return run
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

    private var today: Day { Day.on(.now) }

    private static let sampleRoutine: Routine? = {
        guard let url = Bundle.main.url(forResource: "sample-plan", withExtension: "json"),
              let data = try? Data(contentsOf: url)
        else { return nil }
        return try? Program.decode(from: data).routine
    }()
}
#endif
