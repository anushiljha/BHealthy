/// The weight to start an exercise with today, why, and the session it came
/// from.
public struct Suggestion: Sendable, Equatable {
    public enum Reason: Sendable, Equatable {
        /// Never done: work up to a working weight in the first set.
        case findWorkingWeight
        /// The same weight as last time.
        case same
        /// Every set reached the top last time.
        case addStep
        /// The plan's deload: too many sessions in a row with a failed set.
        case deload
        /// A picked week, such as a lighter week.
        case lighterWeek
        /// First time at this target: the weight from another target, as is.
        case fromOtherTarget
        /// A bodyweight exercise reached the top: time for a harder version.
        case topReached
    }

    /// Nil when there's nothing to go on yet.
    public let weight: Double?
    public let reason: Reason
    /// The session the suggestion comes from, shown as ghost numbers.
    public let lastTime: LoggedExercise?

    public init(weight: Double?, reason: Reason, lastTime: LoggedExercise?) {
        self.weight = weight
        self.reason = reason
        self.lastTime = lastTime
    }

    /// Where a set's weight starts: the suggestion for the first set, then
    /// the weight of the set before, whatever happened in it.
    public func startingWeight(after earlierSets: [LoggedSet]) -> Double? {
        earlierSets.last?.weight ?? weight
    }
}

extension RulesEngine {
    /// Double progression: keep a weight until every set reaches the top of
    /// the target, then add the step.
    ///
    /// History is per exercise and target. Sessions in a picked week are
    /// skipped unless they're all there is. Sessions that counted the weight
    /// another way are always skipped: one side never follows a full number.
    ///
    /// `step` is your step for this exercise at today's gym, and `loadedWith`
    /// what it loads with there, or nil for the plan's own.
    public func suggestion(
        for exercise: Exercise,
        target: Target,
        week: PlanWeek,
        step: Double,
        loadedWith: Exercise.LoadedWith? = nil,
        history: [LoggedSession]
    ) -> Suggestion {
        let loadedWith = loadedWith ?? exercise.defaultLoadedWith
        var done: [(picked: Bool, entry: LoggedExercise)] = []
        for session in history where session.counts {
            for entry in session.exercises
            where entry.exercise == exercise.id && !entry.sets.isEmpty && exercise.counts(entry, as: loadedWith) {
                done.append((session.pickedWeek, entry))
            }
        }
        let sameTarget = done.filter { $0.entry.target == target }
        let ordinary = sameTarget.filter { !$0.picked }

        let basis: LoggedExercise
        let isOtherTarget: Bool
        if let match = ordinary.last ?? sameTarget.last {
            basis = match.entry
            isOtherTarget = false
        } else if let other = done.last(where: { !$0.picked }) ?? done.last {
            basis = other.entry
            isOtherTarget = true
        } else {
            return Suggestion(weight: nil, reason: .findWorkingWeight, lastTime: nil)
        }
        let working = Weights.working(basis.sets)

        if week.isPicked {
            let weight = exercise.load == .bodyweight
                ? working
                : Weights.easier(working, byPercent: Self.lighterWeekPercent, step: step, load: exercise.load)
            return Suggestion(weight: weight, reason: .lighterWeek, lastTime: basis)
        }
        if isOtherTarget {
            return Suggestion(weight: working, reason: .fromOtherTarget, lastTime: basis)
        }

        let reachedTop = basis.sets.count >= basis.plannedSets.low
            && basis.sets.allSatisfy { basis.target.reachesTop($0.count) }
        if exercise.load == .bodyweight {
            return Suggestion(weight: working, reason: reachedTop ? .topReached : .same, lastTime: basis)
        }
        if reachedTop {
            let next = exercise.load == .assistance ? max(0, working - step) : working + step
            return Suggestion(weight: next, reason: .addStep, lastTime: basis)
        }

        if let deload = program.progression.deload {
            var failedInARow = 0
            for item in ordinary.reversed() {
                let failed = item.entry.sets.contains { item.entry.target.isFailed($0.count) }
                guard failed, Weights.working(item.entry.sets) == working else { break }
                failedInARow += 1
            }
            if failedInARow >= deload.afterFailedSessions {
                let lower = Weights.easier(working, byPercent: deload.percent, step: step, load: exercise.load)
                return Suggestion(weight: lower, reason: .deload, lastTime: basis)
            }
        }

        return Suggestion(weight: working, reason: .same, lastTime: basis)
    }
}
