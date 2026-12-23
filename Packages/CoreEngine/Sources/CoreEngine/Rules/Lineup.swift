/// What to load for a lift today, and how that compares with last time.
public struct TodaysLoad: Sendable, Equatable {
    /// Nil for a lift never done, whose first set finds its weight.
    public let weight: Double?
    /// What today adds to last time's weight, on the days it adds a step. It's
    /// negative on an assist machine, where going up means less help.
    public let change: Double?

    public init(weight: Double?, change: Double? = nil) {
        self.weight = weight
        self.change = change
    }
}

/// One lift of the next workout, for Today's list: what the plan asks for and what
/// to load.
public struct LineupLift: Sendable, Equatable {
    /// The block it's in, counted from 0. The lifts of a superset share one.
    public let block: Int
    public let exercise: String
    public let target: Target
    /// The slot's sets after the week's cap.
    public let sets: IntRange
    /// Nil for a bodyweight lift, which loads with nothing.
    public let loadedWith: Exercise.LoadedWith?
    public let load: TodaysLoad

    public init(
        block: Int, exercise: String, target: Target, sets: IntRange,
        loadedWith: Exercise.LoadedWith?, load: TodaysLoad
    ) {
        self.block = block
        self.exercise = exercise
        self.target = target
        self.sets = sets
        self.loadedWith = loadedWith
        self.load = load
    }
}

extension RulesEngine {
    /// Every lift of `workout`, in its order, as this week sets it. `steps` and
    /// `loads` are your weight steps and your plates or pin at today's gym, where
    /// they aren't the plan's.
    public func lineup(
        of workout: Workout, week: PlanWeek, history: [LoggedSession],
        steps: [String: Double] = [:], loads: [String: Exercise.LoadedWith] = [:]
    ) -> [LineupLift] {
        workout.blocks.enumerated().flatMap { index, block in
            block.slots.compactMap { slot -> LineupLift? in
                guard let exercise = program.exercise(slot.exercise) else { return nil }
                let loadedWith = exercise.loadedWith(picked: loads[exercise.id])
                return LineupLift(
                    block: index, exercise: exercise.id, target: slot.target,
                    sets: plan(for: slot, week: week).sets, loadedWith: loadedWith,
                    load: todaysLoad(
                        for: exercise, target: slot.target, week: week,
                        step: steps[exercise.id] ?? exercise.defaultStep, loadedWith: loadedWith, history: history
                    )
                )
            }
        }
    }

    /// What to load for the next set of `exercise`: the suggestion for its first set,
    /// then the weight of the set before. The change goes once you've picked another
    /// weight than the one it leads to.
    public func todaysLoad(
        for exercise: Exercise, target: Target, week: PlanWeek, step: Double,
        loadedWith: Exercise.LoadedWith? = nil, after earlierSets: [LoggedSet] = [], history: [LoggedSession]
    ) -> TodaysLoad {
        let suggestion = suggestion(
            for: exercise, target: target, week: week, step: step, loadedWith: loadedWith, history: history
        )
        let weight = suggestion.startingWeight(after: earlierSets)
        guard suggestion.reason == .addStep, let risen = suggestion.weight, weight == risen,
              let lastTime = suggestion.lastTime
        else { return TodaysLoad(weight: weight) }
        let change = risen - Weights.working(lastTime.sets)
        // An assist machine already at no help has nothing left to take away.
        return TodaysLoad(weight: weight, change: change == 0 ? nil : change)
    }
}

extension LoggedExercise {
    /// Where the lift stands, as far as its sets tell. Whether it's put off is only
    /// known while the session is open.
    public var state: SessionLift.State {
        SessionLift(block: block, slot: 0, planned: plannedSets.high, logged: sets.count, skipped: skippedSets).state
    }
}
