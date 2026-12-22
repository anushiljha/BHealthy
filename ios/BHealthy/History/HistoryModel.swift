import CoreEngine
import DesignTokens

/// What opens an exercise's history: the exercise, and the target it was
/// tapped at. It carries the exercise itself, since the plan may not have it
/// any more.
nonisolated struct HistoryLink: Hashable {
    let exercise: Exercise
    let target: Target
}

/// Everything the history screen draws, worked out once from the plan and the
/// sessions, so the gallery can draw it from made-up ones.
struct HistoryModel {
    let program: Program
    let exercise: Exercise
    let history: ExerciseHistory
    /// The targets the chip switches between.
    let targets: [Target]
    let step: Double
    let today: Day

    init(program: Program, exercise: Exercise, target: Target, step: Double?, sessions: [LoggedSession], today: Day) {
        let engine = RulesEngine(program: program)
        let step = step ?? exercise.defaultStep
        let known = engine.targets(for: exercise.id, history: sessions)
        self.program = program
        self.exercise = exercise
        self.step = step
        self.today = today
        history = engine.exerciseHistory(for: exercise, target: target, step: step, history: sessions)
        targets = known.contains(target) ? known : [target] + known
    }

    var target: Target { history.target }
    var entries: [ExerciseHistory.Entry] { history.entries }

    /// The target after this one, going round; nil with only one.
    var nextTarget: Target? {
        guard targets.count > 1, let index = targets.firstIndex(of: target) else { return nil }
        return targets[(index + 1) % targets.count]
    }

    /// The workouts that ask for this exercise at this target.
    var workouts: [Workout] {
        RulesEngine(program: program).workouts(with: exercise.id, at: target)
    }

    func chart(width: Double) -> ClimbChart {
        // With no next time, the stairs stay level past the last session, and
        // the view leaves that part out.
        let next = history.next.map { $0.weight ?? 0 }
            ?? history.climb.last?.weight ?? entries.last?.weight ?? 0
        return ClimbChart(
            sessions: entries.map { ClimbChart.Session(weight: $0.weight, isAside: $0.isPickedWeek) },
            next: next,
            step: step,
            width: width,
            lowerIsBetter: exercise.load == .assistance
        )
    }
}
