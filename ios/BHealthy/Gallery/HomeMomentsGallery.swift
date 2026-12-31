#if DEBUG
import CoreEngine
import DesignSystem
import DesignTokens
import SwiftUI

/// Every moment of Home in both modes, worked out by the rules engine from
/// made-up sessions on the sample plan. Debug builds only.
struct HomeMomentsGallery: View {
    @State private var isDark = false
    @State private var hour = 9
    private let examples = Example.all()

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: Space.xxl) {
                    VStack(alignment: .leading, spacing: Space.m) {
                        Text("Home's moments")
                            .typeStyle(TypeScale.title)
                        SegmentedSwitch(
                            "Mode", selection: isDark, options: [false, true],
                            title: { $0 ? "Dark" : "Light" }, onSelect: { isDark = $0 }
                        )
                        SegmentedSwitch(
                            "Time", selection: hour, options: [9, 18, 22],
                            title: { [9: "Morning", 18: "Sunset", 22: "Night"][$0] ?? "" }, onSelect: { hour = $0 }
                        )
                    }
                    .padding(.horizontal, Space.inset)
                    ForEach(examples) { example in
                        VStack(alignment: .leading, spacing: Space.s) {
                            CardTag(example.id)
                                .padding(.horizontal, Space.inset)
                            VStack(spacing: -StepLayout.underSheet) {
                                HomeScene(
                                    model: example.model, hour: hour, width: proxy.size.width, topInset: Space.xxxl,
                                    lifts: example.model.lifts, flowersOpen: example.model.garden.earned.count
                                )
                                HomeSheet(model: example.model)
                            }
                        }
                    }
                }
                .padding(.vertical, Space.xl)
            }
        }
        .background(.page)
        .environment(\.colorScheme, isDark ? .dark : .light)
    }
}

private struct Example: Identifiable {
    let id: String
    let model: HomeModel

    /// The days of the lifts are counted from a Monday, as in the engine's tests.
    static func all() -> [Example] {
        guard let program = samplePlan,
              let monday = Day(year: 2026, month: 12, day: 14)
        else { return [] }
        let phase = program.phases[0]
        let gym = program.defaultGym ?? program.gyms[0]
        // Four good weeks behind each example, but the first day.
        let earlier = [-28, -25, -21, -18, -14, -11, -7, -5]

        func session(
            _ index: Int, on day: Day, isHard: Bool = false, setsDone: Int? = nil, side: Double? = nil
        ) -> LoggedSession {
            let entry = phase.rotation[index % phase.rotation.count]
            let exercises = (program.workout(entry)?.blocks.flatMap(\.slots) ?? []).enumerated().map { place, slot in
                // The first two lifts climb and the third stands still.
                let count = isHard ? max(1, slot.target.failsBelow - 1) : slot.target.failsBelow
                let climbing = 50 + (place < 2 ? 5 * Double(index / phase.rotation.count) : 0)
                return LoggedExercise(
                    exercise: slot.exercise, target: slot.target, plannedSets: slot.sets,
                    sets: Array(repeating: LoggedSet(weight: side ?? climbing, count: count), count: setsDone ?? slot.sets.low)
                )
            }
            return LoggedSession(
                day: day, phase: phase.id, rotationWorkout: entry,
                weekType: program.weeks.defaultType, exercises: exercises
            )
        }

        func example(
            _ id: String, on offset: Int, lifts: [Int], isHard: Bool = false, isOpen: Bool = false, isFirst: Bool = false,
            hasFirstPlate: Bool = false
        ) -> Example {
            let days = (isFirst ? [] : earlier) + lifts
            let today = monday.adding(days: offset)
            let history = days.enumerated().map { index, day in
                session(
                    index, on: monday.adding(days: day), isHard: isHard && index == days.count - 1,
                    side: hasFirstPlate ? (index == days.count - 1 ? 45 : 25) : nil
                )
            }
            let input = TodayInput(
                phase: phase, gym: gym, history: history,
                openSession: isOpen ? session(days.count, on: today, setsDone: 1) : nil, today: today
            )
            let weighIns = isFirst ? [] : stride(from: -49, through: 0, by: 3).map { day in
                WeighIn(day: today.adding(days: day), pounds: 180 - Double(day + 49) * 0.08 + Double(day % 4) * 0.4)
            }
            return Example(id: id, model: HomeModel(
                program: program, input: input, weighIns: weighIns, goal: isFirst ? nil : 170, name: "Sam", minutesToday: 52
            ))
        }

        return [
            example("1 · Session open", on: 2, lifts: [0], isOpen: true),
            Example(id: "2 · No plan", model: HomeModel(today: monday, name: "Sam")),
            example("3 · First day", on: 0, lifts: [], isFirst: true),
            example("4 · First one back", on: 8, lifts: [0, 8]),
            example("5 · Week made", on: 2, lifts: [0, 2]),
            example("6 · Full week made", on: 4, lifts: [0, 2, 4]),
            example("7 · Done today", on: 0, lifts: [0]),
            example("8 · Back after a break", on: 11, lifts: [0, 2]),
            example("9 · Rest day", on: 1, lifts: [0]),
            example("10 · After a hard session", on: 2, lifts: [0], isHard: true),
            example("11 · New week", on: 0, lifts: [-3]),
            example("12 · Out of reach", on: 6, lifts: [-1]),
            example("13 · Nearly there", on: 2, lifts: [0]),
            example("14 · Good week, going on", on: 4, lifts: [0, 2]),
            example("15 · Full week, going on", on: 6, lifts: [0, 2, 4]),
            example("16 · Any other day", on: 2, lifts: [-3]),
            example("A first plate a side", on: 2, lifts: [0, 2], hasFirstPlate: true),
            example("The day after it", on: 3, lifts: [0, 2], hasFirstPlate: true),
        ]
    }

    private static var samplePlan: Program? {
        guard let url = Bundle.main.url(forResource: "sample-plan", withExtension: "json"),
              let data = try? Data(contentsOf: url)
        else { return nil }
        return try? Program.decode(from: data)
    }
}
#endif
