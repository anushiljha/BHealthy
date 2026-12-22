/// A lighter warm-up set of the lift you start with. It's never logged as a set.
public struct RampSet: Sendable, Equatable {
    public let percent: Int
    public let reps: Int
    public let weight: Double

    public init(percent: Int, reps: Int, weight: Double) {
        self.percent = percent
        self.reps = reps
        self.weight = weight
    }
}

extension RulesEngine {
    /// The lighter sets that end `workout`'s warm-up, for `exercise`, the lift
    /// you start with: each a percent of `startingWeight` rounded to `step`.
    ///
    /// A set that rounds to 0, to the starting weight or above, or to the same
    /// weight as the one before is left out. With no starting weight, or on a
    /// bodyweight or assisted exercise, there are none.
    public func rampUp(
        for exercise: Exercise, in workout: Workout, startingWeight: Double?, step: Double
    ) -> [RampSet] {
        let isWeighed = exercise.load == .total || exercise.load == .perHand
        guard isWeighed, let working = startingWeight, working > 0,
              let steps = workout.warmup.flatMap({ program.warmup($0)?.rampUp })
        else { return [] }

        var sets: [RampSet] = []
        for rampStep in steps {
            let weight = Weights.round(
                working * Double(rampStep.percent) / 100,
                toStep: step,
                tiesUp: false
            )
            guard weight > 0, weight < working, weight != sets.last?.weight else { continue }
            sets.append(RampSet(percent: rampStep.percent, reps: rampStep.reps, weight: weight))
        }
        return sets
    }
}
