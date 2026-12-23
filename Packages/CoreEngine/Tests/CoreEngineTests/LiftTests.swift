import Testing
@testable import CoreEngine

struct LiftTests {
    let start = day(2026, 1, 5)
    let pulldownTarget = Target(.reps, IntRange(10, 12))
    let pullUpTarget = Target(.reps, IntRange(6, 10))

    func squats(_ offset: Int, _ weight: Double, _ reps: Int = 7, picked: Bool = false) -> LoggedSession {
        session(start.adding(days: offset), picked: picked, exercises: [logged([(weight, reps), (weight, reps), (weight, reps)])])
    }

    func one(_ offset: Int, _ exercise: String, _ target: Target, _ weight: Double, _ reps: Int = 8) -> LoggedSession {
        session(start.adding(days: offset), exercises: [logged(exercise, target, [(weight, reps), (weight, reps)])])
    }

    @Test func climbsRankBySteps() throws {
        let engine = try TestPlan.engine()
        let history = [
            squats(0, 100), one(1, "pulldown", pulldownTarget, 80),
            one(2, "assisted-pull-up", pullUpTarget, 40),
            squats(7, 110), one(8, "pulldown", pulldownTarget, 85),
            one(9, "assisted-pull-up", pullUpTarget, 25),
        ]
        let today = start.adding(days: 10)
        let climbs = engine.climbs(history: history, today: today)
        #expect(climbs.map(\.exercise) == ["assisted-pull-up", "squat"])
        #expect(climbs[0].change == -15)
        #expect(climbs[1].since == start)
        #expect(climbs[1].target == squatTarget)
        #expect(climbs[1].points.map(\.weight) == [100, 110])
        // At a 2.5 lb step the pulldown's 5 lb is two steps, a tie with squat,
        // and it was done last.
        let small = engine.climbs(history: history, today: today, steps: ["pulldown": 2.5])
        #expect(small.map(\.exercise) == ["assisted-pull-up", "pulldown"])
    }

    @Test func onlyOrdinarySessionsAtTheSameTargetInTheWindowCount() throws {
        let engine = try TestPlan.engine()
        let other = session(start.adding(days: 8), exercises: [logged("squat", Target(.reps, IntRange(3, 5)), [(150, 5)])])
        // Picked weeks and other targets don't make a climb.
        #expect(engine.climbs(history: [squats(0, 90, picked: true), squats(7, 100)], today: start.adding(days: 8)).isEmpty)
        #expect(engine.climbs(history: [squats(0, 100), other], today: start.adding(days: 9)).isEmpty)
        // The first session leaves the window after 56 days.
        let history = [squats(0, 100), squats(7, 105), squats(14, 110)]
        #expect(engine.climbs(history: history, today: start.adding(days: 55)).first?.change == 10)
        #expect(engine.climbs(history: history, today: start.adding(days: 56)).first?.change == 5)
    }

    @Test func liftsThatHeldOrFellArentClimbing() throws {
        let engine = try TestPlan.engine()
        #expect(engine.climbs(history: [squats(0, 100), squats(7, 100)], today: start.adding(days: 8)).isEmpty)
        #expect(engine.climbs(history: [squats(0, 100), squats(7, 95)], today: start.adding(days: 8)).isEmpty)
        #expect(engine.climbs(history: [squats(0, 100)], today: start).isEmpty)
    }

    @Test func aStallIsTheSameWeightAndNoMoreReps() throws {
        let engine = try TestPlan.engine()
        let today = start.adding(days: 20)
        let stall = try #require(engine.stall(history: [squats(0, 100), squats(7, 100)], today: today))
        #expect(stall.exercise == "squat" && stall.weight == 100 && stall.sessions == 2 && stall.easesTo == nil)
        #expect(engine.stall(history: [squats(0, 100, 6), squats(7, 100, 7)], today: today) == nil)
        #expect(engine.stall(history: [squats(0, 95), squats(7, 100)], today: today) == nil)
        // Every set at the top: it goes up next time, so it isn't stuck.
        #expect(engine.stall(history: [squats(0, 100, 8), squats(7, 100, 8)], today: today) == nil)
    }

    @Test func theLongestStallComesFirst() throws {
        let engine = try TestPlan.engine()
        let history = [
            squats(0, 100), squats(3, 100), one(4, "pulldown", pulldownTarget, 80, 10),
            squats(6, 100), one(7, "pulldown", pulldownTarget, 80, 10),
        ]
        let stall = try #require(engine.stall(history: history, today: start.adding(days: 8)))
        #expect(stall.exercise == "squat" && stall.sessions == 3)
        // On a tie, the lift done last.
        let tied = try #require(engine.stall(history: Array(history.dropFirst()), today: start.adding(days: 8)))
        #expect(tied.exercise == "pulldown")
        // And nothing from long ago.
        #expect(engine.stall(history: history, today: start.adding(days: 90)) == nil)
    }

    @Test func aStallDueADeloadSaysWhereItDropsTo() throws {
        let engine = try TestPlan.engine()
        let stall = try #require(engine.stall(history: [squats(0, 100, 5), squats(7, 100, 5)], today: start.adding(days: 8)))
        #expect(stall.easesTo == 90)
    }

    @Test func aSwitchFromPlatesToAPinIsNeitherAClimbNorAStall() throws {
        let engine = try TestPlan.engine()
        func squat(_ offset: Int, _ loadedWith: Exercise.LoadedWith, _ weight: Double) -> LoggedSession {
            session(start.adding(days: offset), exercises: [logged(with: loadedWith, [(weight, 7), (weight, 7), (weight, 7)])])
        }
        let today = start.adding(days: 20)
        let switched = [squat(0, .plates, 90), squat(3, .pin, 180)]
        #expect(engine.climbs(history: switched, today: today).isEmpty)
        #expect(engine.stall(history: [squat(0, .plates, 90), squat(3, .pin, 90)], today: today) == nil)

        let climb = try #require(engine.climbs(history: switched + [squat(6, .pin, 185)], today: today).first)
        #expect(climb.points.map(\.weight) == [180, 185])
        let stall = try #require(engine.stall(history: [squat(0, .plates, 90), squat(3, .plates, 90)], today: today))
        #expect(stall.weight == 90 && stall.sessions == 2)
    }

    @Test func theNewsFollowsWhatALiftLoadsWithAtThisGym() throws {
        let engine = try TestPlan.engine()
        let workout = try #require(engine.program.workout("a"))
        let week = try engine.week("normal")
        let history = [session(start, exercises: [logged(with: .plates, [(90, 8), (90, 8), (90, 8)])])]
        #expect(engine.nextRise(in: workout, week: week, history: history) == nil)
        let rise = engine.nextRise(in: workout, week: week, history: history, loads: ["squat": .plates])
        #expect(rise == NextRise(exercise: "squat", weight: 95))
    }

    @Test func theNewsIsTheFirstLiftThatAddsAStep() throws {
        let engine = try TestPlan.engine()
        let workout = try #require(engine.program.workout("a"))
        let week = try engine.week("normal")
        #expect(engine.nextRise(in: workout, week: week, history: [squats(0, 100)]) == nil)
        let rise = engine.nextRise(in: workout, week: week, history: [squats(0, 100, 8)], steps: ["squat": 2.5])
        #expect(rise == NextRise(exercise: "squat", weight: 102.5))
        let lighter = try engine.week("lighter", picked: true)
        #expect(engine.nextRise(in: workout, week: lighter, history: [squats(0, 100, 8)]) == nil)
    }
}
