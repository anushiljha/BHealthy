import Testing
@testable import CoreEngine

struct RampUpTests {
    /// The lighter sets of `workoutID` when it starts with `exerciseID`.
    func ramp(
        _ workoutID: String, _ exerciseID: String = "squat", from weight: Double?, step: Double = 5
    ) throws -> [RampSet] {
        let engine = try TestPlan.engine()
        let workout = try #require(engine.program.workout(workoutID))
        let exercise = try #require(engine.program.exercise(exerciseID))
        return engine.rampUp(for: exercise, in: workout, startingWeight: weight, step: step)
    }

    @Test func worksOutEachStepsWeight() throws {
        #expect(try ramp("a", from: 100) == [
            RampSet(percent: 50, reps: 8, weight: 50),
            RampSet(percent: 75, reps: 4, weight: 75),
        ])
    }

    @Test func roundsToTheStepWithTiesGoingLighter() throws {
        #expect(try ramp("a", from: 135) == [
            RampSet(percent: 50, reps: 8, weight: 65),
            RampSet(percent: 75, reps: 4, weight: 100),
        ])
    }

    @Test func leavesOutStepsThatRoundToNothingNewOrTooHeavy() throws {
        #expect(try ramp("a", from: 10) == [RampSet(percent: 50, reps: 8, weight: 5)])
        #expect(try ramp("a", from: 4).isEmpty)
    }

    @Test func followsTheLiftYouStartWith() throws {
        #expect(try ramp("a", "pulldown", from: 60) == [
            RampSet(percent: 50, reps: 8, weight: 30),
            RampSet(percent: 75, reps: 4, weight: 45),
        ])
        #expect(try ramp("a", "db-press", from: 20).map(\.weight) == [10, 15])
    }

    @Test func returnsNothingWithoutAWeightToWorkFrom() throws {
        #expect(try ramp("a", from: nil).isEmpty)
        #expect(try ramp("a", from: 0).isEmpty)
        // Less help isn't a lighter set, and a plank has no weight to lower.
        #expect(try ramp("c", "assisted-pull-up", from: 40).isEmpty)
        #expect(try ramp("a", "plank", from: 10).isEmpty)
    }

    @Test func returnsNothingWithoutARampUp() throws {
        #expect(try ramp("b", from: 100).isEmpty)
    }
}
