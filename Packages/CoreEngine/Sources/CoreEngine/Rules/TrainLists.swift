/// One card of the Train tab's Exercises (docs/specs/train.md): a workout and
/// the exercises listed under it.
public struct ExerciseGroup: Sendable, Equatable {
    /// Nil for the last group, "No longer in the plan".
    public let workout: String?
    public let rows: [ExerciseRow]
}

public struct ExerciseRow: Sendable, Equatable {
    public let exercise: String
    public let name: String
    /// Its climb at the target it was last done at, or at the plan's first
    /// target when it hasn't been done.
    public let history: ExerciseHistory

    /// The target its history opens at.
    public var target: Target { history.target }

    /// The working weight, or nil before the first session. A picked week, such
    /// as a lighter one, only shows when there's nothing else.
    public var weight: Double? { latest?.weight }

    /// The session its tile shows.
    public var latest: ExerciseHistory.Entry? {
        history.climb.last ?? history.entries.last
    }

    /// How far it has come, for the landing of its tile. Nil with nothing gained:
    /// not done twice yet, or eased back to where it began or below.
    public var gain: Gain? {
        if history.isUnloaded {
            return history.countGain.flatMap { $0 > 0 ? .count($0) : nil }
        }
        return history.gain.flatMap { $0 > RulesEngine.weightTolerance ? .weight($0) : nil }
    }

    public enum Gain: Sendable, Equatable {
        /// Pounds more, or pounds less help on an assist machine.
        case weight(Double)
        /// More of what its target counts, for a lift with no weight.
        case count(Int)
    }

    /// The steps of its tile: one for each time it went up. 0 is level ground,
    /// so a lift that eased back below where it began never shows a loss.
    public var steps: Int {
        switch gain {
        case nil: 0
        case .weight: history.stepsUp
        case .count: history.countStepsUp
        }
    }
}

extension RulesEngine {
    /// Every exercise once, under the first workout that asks for it: `phase`'s
    /// rotation, then what gyms run in its place, then the plan's other phases.
    ///
    /// A swap is listed after the exercise it stands in for, once it has been
    /// done. Anything done that no workout has any more comes last, latest
    /// first; `dropped` describes the ones the plan itself has lost. `steps`
    /// are your steps at today's gym.
    public func exerciseList(
        in phase: Phase, steps: [String: Double] = [:], dropped: [Exercise] = [], history: [LoggedSession]
    ) -> [ExerciseGroup] {
        var lastTargets: [String: Target] = [:]
        var latestFirst: [String] = []
        for logged in history.reversed().flatMap({ $0.exercises.reversed() })
        where !logged.sets.isEmpty && lastTargets[logged.exercise] == nil {
            lastTargets[logged.exercise] = logged.target
            latestFirst.append(logged.exercise)
        }

        func row(_ exercise: Exercise, plannedAt target: Target?) -> ExerciseRow? {
            guard let target = lastTargets[exercise.id] ?? target else { return nil }
            return ExerciseRow(
                exercise: exercise.id,
                name: exercise.name,
                history: exerciseHistory(
                    for: exercise, target: target, step: steps[exercise.id] ?? exercise.defaultStep, history: history
                )
            )
        }

        let asked = Set(program.workouts.flatMap(\.blocks).flatMap(\.slots).map(\.exercise))
        var listed: Set<String> = []
        var groups: [ExerciseGroup] = []
        for workout in workouts(from: phase) {
            var rows: [ExerciseRow] = []
            for slot in workout.blocks.flatMap(\.slots) {
                let doneSwaps = slot.swaps.filter { !asked.contains($0) && lastTargets[$0] != nil }
                for id in [slot.exercise] + doneSwaps where listed.insert(id).inserted {
                    guard let exercise = program.exercise(id) else { continue }
                    if let row = row(exercise, plannedAt: slot.target) { rows.append(row) }
                }
            }
            if !rows.isEmpty { groups.append(ExerciseGroup(workout: workout.id, rows: rows)) }
        }

        let gone = latestFirst.filter { !listed.contains($0) }.compactMap { id in
            (program.exercise(id) ?? dropped.first { $0.id == id }).flatMap { row($0, plannedAt: nil) }
        }
        if !gone.isEmpty { groups.append(ExerciseGroup(workout: nil, rows: gone)) }
        return groups
    }

    /// Every workout once, starting with `phase`: each phase's rotation, then
    /// the workouts gyms run in its place, then any no phase uses.
    private func workouts(from phase: Phase) -> [Workout] {
        let phases = [phase] + program.phases.filter { $0.id != phase.id }
        let used = phases.flatMap { phase in
            phase.rotation + program.gyms.flatMap { gym in phase.rotation.compactMap { gym.substitutes[$0] } }
        }
        var seen: Set<String> = []
        return (used + program.workouts.map(\.id))
            .filter { seen.insert($0).inserted }
            .compactMap { program.workout($0) }
    }
}

/// One line of the Train tab's Sessions.
public struct SessionSummary: Sendable, Equatable {
    public let day: Day
    /// The letter on its medallion: the rotation entry's, so a gym's substitute
    /// shows the letter it stood in for.
    public let letter: String
    /// The name of the workout actually done.
    public let workout: String
    /// The gym's name, or nil at the plan's default gym.
    public let gym: String?
    /// How long it ran, or nil for one added on a later day, which nobody timed.
    public let minutes: Int?
    public let sets: Int
    public let failedSets: Int
    /// The workout's blocks, in order.
    public let blocks: [Block]

    /// What became of a block.
    public enum Block: Sendable, Equatable {
        /// `lift` is the first of its lifts you did, by its place in the workout
        /// from 0, which also says which plant it grew.
        case trained(lift: Int)
        case skipped
    }
}

extension Program {
    /// Sums up a finished session. This has to be the plan it was logged under,
    /// because a later one may have renamed or dropped its workout or gym.
    public func summary(of session: LoggedSession, gym gymID: String, minutes: Int?) -> SessionSummary {
        let isDefaultGym = gymID == defaultGym?.id
        return SessionSummary(
            day: session.day,
            letter: workout(session.rotationWorkout)?.letter ?? "?",
            workout: workout(session.workout)?.name ?? session.workout,
            gym: isDefaultGym ? nil : gym(gymID)?.name ?? gymID,
            minutes: minutes,
            sets: session.loggedSetCount,
            failedSets: session.failedSetCount,
            blocks: session.blocks
        )
    }
}

extension LoggedSession {
    /// Each block in the workout's order, trained once any of its lifts has a set.
    var blocks: [SessionSummary.Block] {
        var blocks: [(number: Int, firstDone: Int?)] = []
        for (lift, logged) in exercises.enumerated() {
            if blocks.last?.number != logged.block { blocks.append((logged.block, nil)) }
            if !logged.sets.isEmpty, blocks[blocks.count - 1].firstDone == nil {
                blocks[blocks.count - 1].firstDone = lift
            }
        }
        return blocks.map { $0.firstDone.map { .trained(lift: $0) } ?? .skipped }
    }
}
