import Testing
@testable import CoreEngine

struct RampUpTests {
    func ramp(_ workoutID: String, from weight: Double?, step: Double = 5) throws -> [RampSet] {
        let engine = try TestPlan.engine()
        let workout = try #require(engine.program.workout(workoutID))
        return engine.rampUp(for: workout, startingWeight: weight, step: step)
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

    @Test func showsPercentsWithoutAWeightToWorkFrom() throws {
        let percentsOnly = [
            RampSet(percent: 50, reps: 8, weight: nil),
            RampSet(percent: 75, reps: 4, weight: nil),
        ]
        #expect(try ramp("a", from: nil) == percentsOnly)
        // Workout C opens with an assisted exercise.
        #expect(try ramp("c", from: 40) == percentsOnly)
    }

    @Test func returnsNothingWithoutARampUp() throws {
        #expect(try ramp("b", from: 100).isEmpty)
    }
}
