import Testing
@testable import CoreEngine

struct RoutineTests {
    @Test func theSampleHasOne() throws {
        let routine = try #require(try Sample.check { _ in }.get().program.routine)
        #expect(routine.moves.map(\.name) == ["Cat-cow", "Superman", "Plank", "Heel taps", "Child's pose"])
        #expect(routine.moves[2].hold == Hold(seconds: 35, times: 2))
        #expect(routine.moves[0].hold == nil)
    }

    @Test func aHoldCountsInThenHoldsThenChangesSides() {
        let hold = Hold(seconds: 20, times: 2)
        #expect(hold.totalSeconds == 50)
        #expect(hold.changes == [5, 25, 30, 50])
        #expect(hold.step(at: -3) == .settle(1, secondsLeft: 5))
        #expect(hold.step(at: 0) == .settle(1, secondsLeft: 5))
        #expect(hold.step(at: 4.2) == .settle(1, secondsLeft: 1))
        #expect(hold.step(at: 5) == .hold(1, secondsLeft: 20))
        #expect(hold.step(at: 24.9) == .hold(1, secondsLeft: 1))
        #expect(hold.step(at: 25) == .settle(2, secondsLeft: 5))
        #expect(hold.step(at: 30) == .hold(2, secondsLeft: 20))
        #expect(hold.step(at: 50) == .over)
        #expect(hold.step(at: 9000) == .over)
    }

    @Test func theMovesGoByOneAtATime() {
        var run = RoutineRun(moves: 3)
        #expect(run.move == 0)
        run.pass(done: true)
        run.pass(done: false)
        #expect(run.move == 2)
        #expect(run.done == 1)
        run.pass(done: true)
        #expect(run.move == nil)
        #expect(run.done == 2)
        // A tap after the last changes nothing.
        run.pass(done: true)
        #expect(run.passed == [true, false, true])
    }

    @Test func theRestCanBeSkippedAtOnce() {
        var run = RoutineRun(moves: 4)
        run.pass(done: true)
        run.skipRest()
        #expect(run.passed == [true, false, false, false])
        #expect(run.move == nil)
        run.skipRest()
        #expect(run.passed.count == 4)
    }

    @Test func aChangedRoutineShowsAsAChange() throws {
        let old = try Sample.check { _ in }.get().program
        #expect(!PlanChanges(from: old, to: old).changesRoutine)
        let without = try Sample.check { $0.set([.key("routine")], to: nil) }.get().program
        #expect(PlanChanges(from: old, to: without).changesRoutine)
        #expect(!PlanChanges(from: old, to: without).changesWalkRun)
    }
}
