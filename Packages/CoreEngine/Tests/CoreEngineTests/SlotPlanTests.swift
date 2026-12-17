import Testing
@testable import CoreEngine

struct SlotPlanTests {
    func slot(_ workout: String, block: Int = 0, slot: Int = 0, in engine: RulesEngine) throws -> Slot {
        try #require(engine.program.workout(workout)?.blocks[block].slots[slot])
    }

    @Test func usesTheWeeksRIRWhenTheSlotSetsNone() throws {
        let engine = try TestPlan.engine()
        let plan = engine.plan(for: try slot("a", in: engine), week: try engine.week("normal"))
        #expect(plan.sets == IntRange(3))
        #expect(plan.target == Target(.reps, IntRange(6, 8)))
        #expect(plan.rir == Array(repeating: IntRange(1, 2), count: 3))
    }

    @Test func givesTheLastPlannedSetItsOwnRIR() throws {
        let engine = try TestPlan.engine()
        let plan = engine.plan(for: try slot("a", slot: 1, in: engine), week: try engine.week("normal"))
        #expect(plan.rir == [IntRange(1, 2), IntRange(0, 1)])
    }

    @Test func usesTheSlotsRIROverTheWeeks() throws {
        let engine = try TestPlan.engine()
        let plan = engine.plan(for: try slot("b", in: engine), week: try engine.week("normal"))
        #expect(plan.rir == Array(repeating: IntRange(2), count: 3))
    }

    @Test func letsAnOverridingWeekCapSetsAndReplaceEveryRIR() throws {
        let engine = try TestPlan.engine()
        let easeIn = try engine.week("ease-in")

        let squat = engine.plan(for: try slot("a", in: engine), week: easeIn)
        #expect(squat.sets == IntRange(2))
        #expect(squat.rir == [IntRange(3), IntRange(3)])

        let pulldown = engine.plan(for: try slot("a", slot: 1, in: engine), week: easeIn)
        #expect(pulldown.rir == [IntRange(3), IntRange(3)])

        let plank = engine.plan(for: try slot("a", block: 1, in: engine), week: easeIn)
        #expect(plank.sets == IntRange(2, 2))
    }

    @Test func restsWithinAndAfterEachRoundOfASuperset() throws {
        let engine = try TestPlan.engine()
        let workout = try #require(engine.program.workout("a"))
        let normal = try engine.week("normal")
        let within = IntRange(30, 45)
        let after = IntRange(60, 90)

        #expect(engine.rest(afterSet: 1, slot: 0, block: 0, in: workout, week: normal) == within)
        #expect(engine.rest(afterSet: 1, slot: 1, block: 0, in: workout, week: normal) == after)
        #expect(engine.rest(afterSet: 2, slot: 0, block: 0, in: workout, week: normal) == within)
        #expect(engine.rest(afterSet: 2, slot: 1, block: 0, in: workout, week: normal) == after)
        // The pulldown has only 2 sets, so the squat's third rests like a straight set.
        #expect(engine.rest(afterSet: 3, slot: 0, block: 0, in: workout, week: normal) == after)
    }

    @Test func usesABlocksOwnRestAndNoneAfterTheLastSet() throws {
        let engine = try TestPlan.engine()
        let workout = try #require(engine.program.workout("a"))
        let normal = try engine.week("normal")
        #expect(engine.rest(afterSet: 1, slot: 0, block: 1, in: workout, week: normal) == IntRange(40))
        #expect(engine.rest(afterSet: 2, slot: 0, block: 1, in: workout, week: normal) == IntRange(40))
        #expect(engine.rest(afterSet: 3, slot: 0, block: 1, in: workout, week: normal) == nil)

        let easeIn = try engine.week("ease-in")
        #expect(engine.rest(afterSet: 2, slot: 0, block: 0, in: workout, week: easeIn) == IntRange(30, 45))
        #expect(engine.rest(afterSet: 2, slot: 0, block: 1, in: workout, week: easeIn) == nil)
    }
}
