/// A swap you kept: in `workout` at `gym`, `swap` is done in place of the plan's
/// `exercise`.
public struct KeptSwap: Hashable, Sendable {
    public let workout: String
    public let gym: String
    /// The exercise the plan names.
    public let exercise: String
    public let swap: String

    public init(workout: String, gym: String, exercise: String, swap: String) {
        self.workout = workout
        self.gym = gym
        self.exercise = exercise
        self.swap = swap
    }
}

extension Program {
    /// Whether this plan still has room for `kept`: its workout and gym, and a slot
    /// there that names the exercise and lists the swap.
    public func allows(_ kept: KeptSwap) -> Bool {
        guard gym(kept.gym) != nil, let workout = workout(kept.workout) else { return false }
        return workout.blocks.contains { block in
            block.slots.contains { $0.exercise == kept.exercise && $0.swaps.contains(kept.swap) }
        }
    }

    /// The plan as you do it at `gym`, with your kept swaps in place. Today, Home
    /// and the session all start from this, so they agree.
    ///
    /// A swap the plan doesn't list for that slot is passed over: a newer plan may
    /// have dropped it.
    public func applying(keptSwaps: [KeptSwap], gym: String) -> Program {
        let here = keptSwaps.filter { $0.gym == gym }
        guard !here.isEmpty else { return self }
        var result = self
        result.workouts = workouts.map { workout in
            var workout = workout
            workout.blocks = workout.blocks.map { block in
                var block = block
                block.slots = block.slots.map { slot in
                    let kept = here.first {
                        $0.workout == workout.id && $0.exercise == slot.exercise && slot.swaps.contains($0.swap)
                    }
                    return kept.map { slot.swapped(for: $0.swap) } ?? slot
                }
                return block
            }
            return workout
        }
        return result
    }
}

extension Slot {
    /// What this slot offers in place of `exercise`, the lift in it now: the plan's
    /// own lift first once another one has its place, so you can swap back, then the
    /// plan's swaps, best first.
    public func choices(besides exercise: String) -> [String] {
        ([self.exercise] + swaps).filter { $0 != exercise }
    }

    /// This slot with `swap` in it, at the same sets and target. The exercise it
    /// replaces heads the list of swaps, so you can swap back. The cue goes, since
    /// it's advice for that exercise.
    func swapped(for swap: String) -> Slot {
        var slot = self
        slot.exercise = swap
        slot.swaps = [exercise] + swaps.filter { $0 != swap }
        slot.cue = nil
        return slot
    }
}
