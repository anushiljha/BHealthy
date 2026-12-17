/// What a slot asks for in a given week.
public struct SlotPlan: Sendable, Equatable {
    /// The slot's sets after the week's cap. The app lays out `high`; `low` is
    /// the least that still counts as a full session for progression.
    public let sets: IntRange
    public let target: Target
    /// Target RIR for each planned set, set 1 first.
    public let rir: [IntRange]
}

extension RulesEngine {
    public func plan(for slot: Slot, week: PlanWeek) -> SlotPlan {
        let sets = week.type.maxSets.map { slot.sets.capped(at: $0) } ?? slot.sets
        let rir = (1...sets.high).map { setNumber in
            targetRIR(for: slot, setNumber: setNumber, lastSet: sets.high, week: week)
        }
        return SlotPlan(sets: sets, target: slot.target, rir: rir)
    }

    /// The first that applies: the week's RIR when it overrides slots, the
    /// slot's last-set RIR on the last planned set, the slot's RIR, the week's.
    func targetRIR(for slot: Slot, setNumber: Int, lastSet: Int, week: PlanWeek) -> IntRange {
        if week.type.overridesSlots {
            return week.type.rir
        }
        if setNumber == lastSet, let lastSetRIR = slot.lastSetRIR {
            return lastSetRIR
        }
        return slot.rir ?? week.type.rir
    }

    /// Rest in seconds after set `setNumber` (from 1) of the slot at
    /// `slotIndex` in the block at `blockIndex` (both from 0), or nil after the
    /// workout's last set.
    ///
    /// Within a round, an exercise followed by another gets `withinRound`;
    /// the round's last gets `afterRound`. A slot with fewer sets drops out of
    /// the later rounds.
    public func rest(
        afterSet setNumber: Int,
        slot slotIndex: Int,
        block blockIndex: Int,
        in workout: Workout,
        week: PlanWeek
    ) -> IntRange? {
        let block = workout.blocks[blockIndex]
        let rest = block.rest ?? program.rest
        let planned = block.slots.map { plan(for: $0, week: week).sets.high }

        let laterInRound = planned[(slotIndex + 1)...].contains { $0 >= setNumber }
        if laterInRound {
            return rest.withinRound
        }
        let moreInBlock = planned.contains { $0 > setNumber }
        let moreBlocks = workout.blocks[(blockIndex + 1)...].contains { !$0.slots.isEmpty }
        return moreInBlock || moreBlocks ? rest.afterRound : nil
    }
}
