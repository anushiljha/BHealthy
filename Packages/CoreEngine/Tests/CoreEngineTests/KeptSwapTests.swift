import Testing
@testable import CoreEngine

struct KeptSwapTests {
    /// The test plan, with a cue and two swaps on workout A's pulldown.
    func program() throws -> Program {
        try TestPlan.program {
            $0.replacingOccurrences(
                of: #""exercise": "pulldown", "sets": 2,"#,
                with: #""exercise": "pulldown", "cue": "Elbows down.", "swaps": ["assisted-pull-up", "db-press"], "sets": 2,"#
            )
        }
    }

    func kept(_ swap: String, for exercise: String = "pulldown", workout: String = "a", gym: String = "main") -> KeptSwap {
        KeptSwap(workout: workout, gym: gym, exercise: exercise, swap: swap)
    }

    @Test func aKeptSwapTakesOverTheSlotsSetsAndTarget() throws {
        let program = try program()
        let planned = try #require(program.workout("a")?.blocks[0].slots[1])
        let swapped = try #require(
            program.applying(keptSwaps: [kept("db-press")], gym: "main").workout("a")?.blocks[0].slots[1]
        )
        #expect(swapped.exercise == "db-press")
        #expect(swapped.sets == planned.sets)
        #expect(swapped.target == planned.target)
        #expect(swapped.lastSetRIR == planned.lastSetRIR)
        // Its cue was about the pulldown, which you can now swap back to.
        #expect(planned.cue == "Elbows down.")
        #expect(swapped.cue == nil)
        #expect(swapped.swaps == ["pulldown", "assisted-pull-up"])
    }

    @Test func aSlotOffersItsSwapsAndTheWayBack() throws {
        let slots = try #require(try program().workout("a")?.blocks[0].slots)
        #expect(slots[1].choices(besides: "pulldown") == ["assisted-pull-up", "db-press"])
        #expect(slots[1].choices(besides: "db-press") == ["pulldown", "assisted-pull-up"])
        // The squat lists none.
        #expect(slots[0].choices(besides: slots[0].exercise).isEmpty)
    }

    @Test func aSwapLeavesTheOrderAndTheRestsAlone() throws {
        let program = try program()
        let swapped = program.applying(keptSwaps: [kept("db-press")], gym: "main")
        let lifts = [
            SessionLift(block: 0, slot: 0, planned: 3, logged: 1),
            SessionLift(block: 0, slot: 1, planned: 2),
        ]
        let last = SetPosition(block: 0, slot: 0, set: 1)
        #expect(RulesEngine.nextSet(in: lifts, after: last)?.description == "A2 set 1")
        for plan in [program, swapped] {
            let workout = try #require(plan.workout("a"))
            #expect(RulesEngine(program: plan).rest(after: last, in: lifts, of: workout) == IntRange(30, 45))
        }
    }

    @Test func itHoldsForItsOwnWorkoutAndGym() throws {
        let program = try program()
        for other in [kept("db-press", gym: "home"), kept("db-press", workout: "b")] {
            #expect(program.applying(keptSwaps: [other], gym: "main").workouts == program.workouts)
        }
        let result = program.applying(keptSwaps: [kept("db-press")], gym: "main")
        #expect(result.workouts.dropFirst() == program.workouts.dropFirst())
        #expect(result.workout("a")?.blocks[0].slots[0] == program.workout("a")?.blocks[0].slots[0])
    }

    @Test func aSwapThePlanNoLongerListsIsPassedOver() throws {
        let program = try program()
        for gone in [kept("plank"), kept("db-press", for: "squat"), kept("db-press", for: "leg-press")] {
            #expect(program.applying(keptSwaps: [gone], gym: "main").workouts == program.workouts)
        }
    }

    @Test func todayStartsFromTheKeptSwap() throws {
        let program = try program().applying(keptSwaps: [kept("db-press")], gym: "main")
        let engine = RulesEngine(program: program)
        let target = Target(.reps, IntRange(10, 12))
        let history = [session(day(2026, 1, 5), exercises: [logged("db-press", target, [(40, 12), (40, 12), (40, 12)])])]
        let workout = try #require(program.workout("a"))
        let rise = engine.nextRise(in: workout, week: try engine.week("normal"), history: history)
        #expect(rise == NextRise(exercise: "db-press", weight: 45))
    }

    @Test func aPlanAllowsOnlyASwapItStillLists() throws {
        let program = try program()
        #expect(program.allows(kept("db-press")))
        #expect(!program.allows(kept("plank")))
        #expect(!program.allows(kept("db-press", for: "squat")))
        #expect(!program.allows(kept("db-press", workout: "b")))
        #expect(!program.allows(kept("db-press", workout: "gone")))
        #expect(!program.allows(kept("db-press", gym: "gone")))
    }
}
