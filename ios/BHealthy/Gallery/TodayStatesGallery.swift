#if DEBUG
import CoreEngine
import DesignSystem
import DesignTokens
import SwiftUI

/// Every state of Today's card, built by the rules engine from made-up
/// sessions on the plan in use (or the sample), so each can be checked on the
/// phone without training into it. Debug builds only.
struct TodayStatesGallery: View {
    @Environment(PlanStore.self) private var plans

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.xxl) {
                Text("Today's states")
                    .typeStyle(TypeScale.title)
                if let program = plans.program ?? Self.sample {
                    ForEach(Example.all(for: program, today: Day.on(.now))) { example in
                        VStack(alignment: .leading, spacing: Space.m) {
                            CardTag(example.name)
                            let words = TodayWords(program: program, today: example.today)
                            let note = words.note(for: example.card, lastSession: example.lastSession)
                            MascotNote(first: note.0, second: note.1)
                            WorkoutCard(
                                card: example.card, words: words, gym: example.gym, minutesToday: 52,
                                backupReminder: .lastBackup(daysAgo: 9)
                            )
                        }
                    }
                } else {
                    Text("The sample plan is missing from the app.")
                        .typeStyle(TypeScale.body)
                }
            }
            .padding(.horizontal, Space.inset)
            .padding(.vertical, Space.xl)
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

/// One state, with the inputs that lead to it.
private struct Example: Identifiable {
    let name: String
    let card: TodayCard
    let gym: Gym
    let today: Day
    let lastSession: LoggedSession?

    var id: String { name }

    static func all(for program: Program, today: Day) -> [Example] {
        let engine = RulesEngine(program: program)
        let phase = program.phases[0]
        let rotation = phase.rotation
        let main = program.defaultGym ?? program.gyms[0]

        func session(_ rotationIndex: Int, on day: Day, setsDone: Int? = nil) -> LoggedSession {
            let entry = rotation[rotationIndex % rotation.count]
            let workout = program.workout(entry)
            let exercises = (workout?.blocks.flatMap(\.slots) ?? []).map { slot in
                let count = min(setsDone ?? slot.sets.low, slot.sets.low)
                return LoggedExercise(
                    exercise: slot.exercise,
                    target: slot.target,
                    plannedSets: slot.sets,
                    sets: Array(repeating: LoggedSet(weight: 50, count: slot.target.topFrom), count: count)
                )
            }
            return LoggedSession(
                day: day, phase: phase.id, rotationWorkout: entry,
                weekType: program.weeks.defaultType, exercises: exercises
            )
        }

        func example(
            _ name: String,
            history: [LoggedSession] = [],
            open: LoggedSession? = nil,
            gym: Gym? = nil,
            pick: WeekPick? = nil
        ) -> Example {
            let input = TodayInput(
                phase: phase, gym: gym ?? main, history: history,
                openSession: open, today: today, pick: pick
            )
            return Example(
                name: name, card: engine.today(input), gym: gym ?? main,
                today: today, lastSession: history.last
            )
        }

        let threeWeeksIn = [session(0, on: today.adding(days: -16)), session(1, on: today.adding(days: -2))]
        var examples = [
            example("Ready, first day"),
            example("Ready", history: threeWeeksIn),
        ]
        if let lighter = engine.pickableWeekTypes.first {
            examples.append(example("Lighter week", history: threeWeeksIn, pick: .start(lighter.id, in: phase)))
        }
        if program.gyms.count > 1, let other = program.gyms.first(where: { $0.id != main.id }) {
            examples.append(example("At \(other.name)", history: threeWeeksIn, gym: other))
        }
        examples.append(example("After a break", history: [session(0, on: today.adding(days: -10))]))
        examples.append(example("Done today", history: [session(0, on: today.adding(days: -2)), session(1, on: today)]))
        examples.append(example("Session open", history: threeWeeksIn, open: session(2, on: today, setsDone: 1)))
        return examples
    }
}
#endif
