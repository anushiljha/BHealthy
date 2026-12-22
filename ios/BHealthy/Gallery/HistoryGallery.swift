#if DEBUG
import CoreEngine
import DesignSystem
import DesignTokens
import SwiftUI

/// The history screen's states, drawn from made-up sessions of exercises in
/// the plan in use (or the sample). Debug builds only.
struct HistoryGallery: View {
    @Environment(PlanStore.self) private var plans

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.l) {
                Text("Exercise history")
                    .typeStyle(TypeScale.title)
                if let program = plans.program ?? Self.sample {
                    ForEach(Example.all(for: program, today: Day.on(.now))) { example in
                        NavigationLink {
                            HistoryPage(model: example.model)
                        } label: {
                            Text(example.name)
                                .typeStyle(TypeScale.body)
                                .foregroundStyle(.accentText)
                                .frame(maxWidth: .infinity, minHeight: Sizes.touch, alignment: .leading)
                        }
                        .buttonStyle(JellyButtonStyle())
                    }
                } else {
                    Text("The sample plan is missing from the app.")
                        .typeStyle(TypeScale.body)
                }
            }
            .pageInsets()
        }
        .background(.page)
    }

    private static var sample: Program? {
        guard let url = Bundle.main.url(forResource: "sample-plan", withExtension: "json"),
              let data = try? Data(contentsOf: url)
        else { return nil }
        return try? Program.decode(from: data)
    }
}

/// One state, with the sessions that lead to it.
private struct Example: Identifiable {
    let name: String
    let model: HistoryModel

    var id: String { name }

    /// One made-up session: its weight in steps from the start, and how far
    /// up the target's range each set got. Below 0 fails.
    private struct Made {
        let steps: Double
        let sets: [Double]
        var isLighter = false
    }

    static func all(for program: Program, today: Day) -> [Example] {
        let slots = program.workouts.flatMap(\.blocks).flatMap(\.slots)
        // The sample plan has no lighter week to pick, so its examples skip it.
        let lighter = RulesEngine(program: program).pickableWeekTypes.first?.id

        func slot(where matches: (Exercise) -> Bool) -> (Exercise, Target)? {
            for slot in slots {
                if let exercise = program.exercise(slot.exercise), matches(exercise) { return (exercise, slot.target) }
            }
            return nil
        }

        func example(
            _ name: String, _ found: (Exercise, Target)?, from start: Double, _ made: [Made], showing: Target? = nil
        ) -> Example? {
            guard let (exercise, target) = found else { return nil }
            let made = made.filter { !$0.isLighter || lighter != nil }
            let room = Double(target.topFrom - target.failsBelow)
            let direction: Double = exercise.load == .assistance ? -1 : 1
            let sessions = made.enumerated().map { index, session in
                let weight = max(0, start + direction * session.steps * exercise.defaultStep)
                let sets = session.sets.map { share in
                    LoggedSet(weight: weight, count: max(1, target.failsBelow + Int((share * room).rounded(.down))))
                }
                return LoggedSession(
                    day: today.adding(days: 7 * (index - made.count)),
                    phase: program.phases[0].id,
                    rotationWorkout: program.phases[0].rotation[0],
                    weekType: session.isLighter ? lighter ?? program.weeks.defaultType : program.weeks.defaultType,
                    pickedWeek: session.isLighter,
                    exercises: [LoggedExercise(
                        exercise: exercise.id, target: target, plannedSets: IntRange(session.sets.count), sets: sets
                    )]
                )
            }
            return Example(name: name, model: HistoryModel(
                program: program, exercise: exercise, target: showing ?? target, step: nil,
                sessions: sessions, today: today
            ))
        }

        let climb = [
            Made(steps: 0, sets: [0, 0, 0]), Made(steps: 0, sets: [0.5, 0.5, 0.5]), Made(steps: 0, sets: [1, 1, 1]),
            Made(steps: 1, sets: [0.5, 0, 0]), Made(steps: 1, sets: [1, 1, 1]),
            Made(steps: 2, sets: [0.5, 0, -1]), Made(steps: 2, sets: [1, 0.5, 0.5]),
            Made(steps: -2, sets: [1, 1], isLighter: true), Made(steps: 2, sets: [1, 1, 1]),
            Made(steps: 3, sets: [1, 0.5, 0.5]), Made(steps: 3, sets: [1, 1, 1]),
            Made(steps: 4, sets: [1, 1, 0.5]), Made(steps: 4, sets: [1, 1, 1]),
        ]
        let year = (0..<48).map { week in
            Made(steps: Double(week / 4), sets: Array(repeating: Double(week % 4) / 3, count: 3))
        }
        let stuck = [Made(steps: 0, sets: [1, 1, 1])] + (0..<4).map { _ in Made(steps: 1, sets: [0.5, 0, -1]) }
        let loaded = slot { $0.load == .total }
        let other = Target(.reps, IntRange(25, 30))
        // No plan has this one, as when a new version drops an exercise.
        let dropped = try? JSONDecoder().decode(
            Exercise.self, from: Data(#"{ "id": "dropped-lift", "name": "Dropped lift", "load": "total" }"#.utf8)
        )
        return [
            example(lighter == nil ? "A climb" : "A climb with a lighter week", loaded, from: 215, climb),
            example("The first session", loaded, from: 215, Array(climb.prefix(1))),
            example("The same weight three times", loaded, from: 215, Array(climb.prefix(2)) + [Made(steps: 0, sets: [0.5, 0.5])]),
            example("Failed sets, easing back", loaded, from: 215, stuck),
            example("Nearly a year", loaded, from: 100, year),
            example("A target not used yet", loaded, from: 215, climb, showing: other),
            example("Never done", loaded, from: 0, []),
            example("No longer in the plan", dropped.flatMap { old in loaded.map { (old, $0.1) } }, from: 215, climb),
            lighter == nil
                ? nil
                : example("Only a lighter week", loaded, from: 215, [Made(steps: 0, sets: [1, 1], isLighter: true)]),
            example("Dumbbells", slot { $0.load == .perHand }, from: 30, climb),
            example("An assist machine", slot { $0.load == .assistance }, from: 80, climb),
            example("Nothing added", slot { $0.load == .bodyweight }, from: 0, Array(climb.prefix(3)).map {
                Made(steps: 0, sets: $0.sets)
            }),
        ].compactMap { $0 }
    }
}
#endif
