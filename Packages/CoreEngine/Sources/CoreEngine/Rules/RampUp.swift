/// A lighter warm-up set on the workout's first exercise. It's a checklist
/// item, never logged as a set.
public struct RampSet: Sendable, Equatable {
    public let percent: Int
    public let reps: Int
    /// Nil when there's no weight to work from, so the checklist shows the
    /// percent instead.
    public let weight: Double?
}

extension RulesEngine {
    /// The warm-up's ramp-up sets for `workout`'s first exercise, each a
    /// percent of `startingWeight` rounded to `step`.
    ///
    /// A set that rounds to 0, to the starting weight or above, or to the
    /// same weight as the one before is left out. With no starting weight, or
    /// on a bodyweight or assisted exercise, every set comes back without a
    /// weight.
    public func rampUp(for workout: Workout, startingWeight: Double?, step: Double) -> [RampSet] {
        guard let warmupID = workout.warmup,
              let steps = program.warmup(warmupID)?.rampUp,
              let firstSlot = workout.blocks.first?.slots.first,
              let exercise = program.exercise(firstSlot.exercise)
        else { return [] }

        let isWeighed = exercise.load == .total || exercise.load == .perHand
        guard isWeighed, let working = startingWeight, working > 0 else {
            return steps.map { RampSet(percent: $0.percent, reps: $0.reps, weight: nil) }
        }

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
