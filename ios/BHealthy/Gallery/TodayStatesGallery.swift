#if DEBUG
import CoreEngine
import DesignSystem
import DesignTokens
import SwiftUI

/// Every state of Today in both modes and at a large text size, worked out by the
/// rules engine from made-up sessions on the sample plan, so each can be checked
/// without training into it. Debug builds only.
struct TodayStatesGallery: View {
    @State private var isDark = false
    @State private var hour = 9
    @State private var isLarge = false
    private let examples = Example.all()

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: Space.xxl) {
                    VStack(alignment: .leading, spacing: Space.m) {
                        Text("Today's states")
                            .typeStyle(TypeScale.title)
                        SegmentedSwitch(
                            "Mode", selection: isDark, options: [false, true],
                            title: { $0 ? "Dark" : "Light" }, onSelect: { isDark = $0 }
                        )
                        SegmentedSwitch(
                            "Time", selection: hour, options: [9, 18, 22],
                            title: { [9: "Morning", 18: "Sunset", 22: "Night"][$0] ?? "" }, onSelect: { hour = $0 }
                        )
                        SegmentedSwitch(
                            "Text", selection: isLarge, options: [false, true],
                            title: { $0 ? "Larger text" : "Your text size" }, onSelect: { isLarge = $0 }
                        )
                    }
                    .padding(.horizontal, Space.inset)
                    ForEach(examples) { example in
                        VStack(alignment: .leading, spacing: Space.s) {
                            CardTag(example.id)
                                .padding(.horizontal, Space.inset)
                            ExampleToday(example: example, hour: hour, width: proxy.size.width)
                        }
                        .modifier(LargerText(isOn: isLarge))
                    }
                }
                .padding(.vertical, Space.xl)
            }
        }
        .background(.page)
        .environment(\.colorScheme, isDark ? .dark : .light)
    }
}

/// One state: its scene, which can grow as after a workout, and its sheet.
private struct ExampleToday: View {
    let example: Example
    let hour: Int
    let width: Double

    /// Changes to play the growing again.
    @State private var plays = 0
    @State private var grows: [Int: IsleView.Grows] = [:]

    var body: some View {
        VStack(spacing: -StepLayout.underSheet) {
            TodayScene(
                model: example.model, hour: hour, width: width, topInset: Space.xxxl,
                island: example.model.island, grows: grows, switchGym: {}
            )
            .id(plays)
            TodaySheet(
                model: example.model,
                seeSession: {
                    // Watch the plants grow, instead of opening a session that isn't there.
                    var before = example.model.island
                    before.plots = before.plots.map { _ in .soil }
                    grows = example.model.island.growth(since: before)
                    plays += 1
                },
                backupReminder: example.isOnlyOnPhone ? nil : .lastBackup(daysAgo: 9),
                isOnlyOnPhone: example.isOnlyOnPhone
            )
        }
    }
}

private struct LargerText: ViewModifier {
    let isOn: Bool

    func body(content: Content) -> some View {
        if isOn {
            content.dynamicTypeSize(.accessibility2)
        } else {
            content
        }
    }
}

/// One state, with what leads to it.
private struct Example: Identifiable {
    let id: String
    let model: TodayModel
    var isOnlyOnPhone = false

    static func all() -> [Example] {
        guard let program = samplePlan,
              let today = Day(year: 2026, month: 12, day: 23)
        else { return [] }
        let phase = program.phases[0]
        let rotation = phase.rotation
        let main = program.defaultGym ?? program.gyms[0]

        /// A workout with `sets(place, planned)` logged for each of its lifts. Every
        /// third lift reaches the top of its target, so it goes up next time.
        func session(
            _ index: Int, on day: Day, sets: (Int, Int) -> Int = { $1 }, skips: (Int, Int) -> Int = { _, _ in 0 }
        ) -> LoggedSession {
            let entry = rotation[index % rotation.count]
            var place = -1
            let exercises = (program.workout(entry)?.blocks ?? []).enumerated().flatMap { block, work in
                work.slots.map { slot in
                    place += 1
                    let exercise = program.exercise(slot.exercise)
                    let weight: Double = switch (exercise?.load, exercise?.loadedWith(picked: nil)) {
                    case (.bodyweight, _): 0
                    case (.perHand, _): 35
                    case (_, .plates): 45
                    default: 60
                    }
                    let count = place.isMultiple(of: 3) ? slot.target.range.high : slot.target.range.low
                    var entry = LoggedExercise(
                        exercise: slot.exercise, target: slot.target, plannedSets: slot.sets,
                        loadedWith: exercise?.loadedWith(picked: nil), block: block,
                        sets: Array(repeating: LoggedSet(weight: weight, count: count), count: sets(place, slot.sets.high))
                    )
                    entry.skippedSets = skips(place, slot.sets.high)
                    return entry
                }
            }
            return LoggedSession(
                day: day, phase: phase.id, rotationWorkout: entry,
                weekType: program.weeks.defaultType, exercises: exercises
            )
        }

        func example(
            _ id: String, history: [LoggedSession] = [], open: LoggedSession? = nil, putOff: Int? = nil,
            last: SetPosition? = nil, gym: Gym? = nil, pick: WeekPick? = nil
        ) -> Example {
            let input = TodayInput(
                phase: phase, gym: gym ?? main, history: history, openSession: open, today: today, pick: pick
            )
            let order = open.map { open in
                var slots: [Int: Int] = [:]
                let lifts = open.exercises.enumerated().map { place, entry in
                    let slot = slots[entry.block, default: 0]
                    slots[entry.block] = slot + 1
                    return SessionLift(
                        block: entry.block, slot: slot, planned: entry.plannedSets.high, logged: entry.sets.count,
                        skipped: entry.skippedSets, isPutOff: place == putOff
                    )
                }
                return TodayModel.Order(lifts: lifts, last: last)
            }
            return Example(id: id, model: TodayModel(program: program, input: input, order: order, minutesToday: 52))
        }

        // The last time each workout was done, a week ago, and A is next.
        let trained = [-9, -7, -5].enumerated().map { session($0, on: today.adding(days: $1)) }
        let halfway = session(
            3, on: today,
            sets: { place, planned in place < 2 ? planned : place == 2 ? 2 : place == 3 ? 1 : 0 },
            skips: { place, planned in place == 5 ? planned : 0 }
        )
        let doneToday = trained + [session(3, on: today)]
        var examples = [
            example("Ready, first day"),
            example("Ready", history: trained),
        ]
        if let lighter = RulesEngine(program: program).pickableWeekTypes.first {
            examples.append(example("Lighter week", history: trained, pick: .start(lighter.id, in: phase)))
            examples.append(example("One lighter workout", history: trained, pick: WeekPick(type: lighter.id, sessionsLeft: 1)))
        }
        if let other = program.gyms.first(where: { $0.id != main.id }) {
            examples.append(example("At \(other.name)", history: trained, gym: other))
        }
        examples += [
            example(
                "Session open", history: trained, open: halfway, putOff: 6,
                last: SetPosition(block: 1, slot: 0, set: 2)
            ),
            example("After a break", history: [session(0, on: today.adding(days: -12))]),
            example("Done today", history: doneToday),
        ]
        var waiting = example("Done today, only on the phone", history: doneToday)
        waiting.isOnlyOnPhone = true
        examples.append(waiting)
        examples.append(Example(id: "No plan", model: TodayModel(today: today)))
        return examples
    }

    /// The sample plan, with a lighter week to pick, which it doesn't have.
    private static var samplePlan: Program? {
        guard let url = Bundle.main.url(forResource: "sample-plan", withExtension: "json"),
              let text = try? String(contentsOf: url, encoding: .utf8)
        else { return nil }
        let lighter = #"{ "id": "lighter", "name": "Lighter week", "rir": 3, "rir_overrides_slots": true, "max_sets": 2 },"#
        let edited = text.replacing(#""types": ["#, with: #""types": ["# + lighter)
        return try? Program.decode(from: Data(edited.utf8))
    }
}
#endif
