import Testing
@testable import CoreEngine

struct WarmupRunTests {
    @Test func goesThroughTheMovesThenTheLighterSets() {
        var run = WarmupRun(moves: 2)
        var steps: [WarmupRun.Step] = []
        #expect(!run.isStarted)
        while let step = run.step(lighterSets: 2), steps.count < 10 {
            steps.append(step)
            run.pass(done: true)
        }
        #expect(steps == [.move(0), .move(1), .lighterSet(0), .lighterSet(1)])
        #expect(run.isStarted)
    }

    @Test func aMovePassedOverIsRememberedAsNotDone() {
        var run = WarmupRun(moves: 3)
        run.pass(done: true)
        run.pass(done: false)
        #expect(run.passed == [true, false])
        #expect(run.movesLeft == 1)
        #expect(run.step(lighterSets: 0) == .move(2))
    }

    @Test func skippingTheWholeWarmupSkipsTheLighterSetsToo() {
        var run = WarmupRun(moves: 3)
        run.pass(done: true)
        run.skipRest()
        #expect(run.step(lighterSets: 2) == nil)
        #expect(run.movesLeft == 0)
        #expect(run.passed == [true])
    }

    @Test func anotherFirstLiftStartsItsOwnLighterSets() {
        var run = WarmupRun(moves: 1)
        run.pass(done: true)
        run.pass(done: true)
        #expect(run.step(lighterSets: 2) == .lighterSet(1))
        run.restartLighterSets()
        #expect(run.step(lighterSets: 2) == .lighterSet(0))
        // One with none goes straight to its own sets.
        #expect(run.step(lighterSets: 0) == nil)
    }
}

struct LiftStateTests {
    func state(logged: Int = 0, skipped: Int = 0, isPutOff: Bool = false) -> SessionLift.State {
        SessionLift(block: 0, slot: 0, planned: 3, logged: logged, skipped: skipped, isPutOff: isPutOff).state
    }

    @Test func saysWhereALiftStands() {
        #expect(state() == .toDo)
        #expect(state(isPutOff: true) == .putOff)
        #expect(state(logged: 1) == .halfDone(setsLeft: 2))
        #expect(state(skipped: 1) == .halfDone(setsLeft: 2))
        #expect(state(logged: 3) == .finished)
        #expect(state(logged: 1, skipped: 2) == .finished)
        #expect(state(skipped: 3) == .skipped)
    }

    @Test func setsLeftMattersMoreThanBeingPutOff() {
        #expect(state(logged: 1, isPutOff: true) == .halfDone(setsLeft: 2))
        #expect(state(skipped: 3, isPutOff: true) == .skipped)
    }
}

struct LoadPickTests {
    @Test func onlyATotalMovesBetweenPlatesAndAPin() throws {
        let program = try TestPlan.program()
        func loaded(_ id: String, picked: Exercise.LoadedWith? = nil) throws -> Exercise.LoadedWith? {
            try #require(program.exercise(id)).loadedWith(picked: picked)
        }
        #expect(try loaded("squat") == .pin)
        #expect(try loaded("squat", picked: .plates) == .plates)
        #expect(try loaded("db-press", picked: .plates) == .dumbbell)
        #expect(try loaded("assisted-pull-up", picked: .plates) == .pin)
        #expect(try loaded("plank", picked: .plates) == nil)
    }
}
