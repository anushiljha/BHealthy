import Testing
@testable import CoreEngine

struct LineupTests {
    let monday = day(2026, 1, 5)
    let pulldownTarget = Target(.reps, IntRange(10, 12))
    let assistTarget = Target(.reps, IntRange(6, 10))

    func lineup(
        _ workout: String = "a", in program: Program? = nil, week: String = "normal", picked: Bool = false,
        history: [LoggedSession] = [], steps: [String: Double] = [:], loads: [String: Exercise.LoadedWith] = [:]
    ) throws -> [LineupLift] {
        let program = try program ?? TestPlan.program()
        let engine = RulesEngine(program: program)
        return engine.lineup(
            of: try #require(program.workout(workout)),
            week: PlanWeek(number: 3, type: try #require(program.weekType(week)), isPicked: picked),
            history: history, steps: steps, loads: loads
        )
    }

    /// Squats at the top of their target, pulldowns short of it.
    var lastTime: LoggedSession {
        session(monday, exercises: [
            logged([(100, 8), (100, 8), (100, 8)]),
            logged("pulldown", pulldownTarget, planned: IntRange(2), [(80, 11), (80, 10)]),
            logged("plank", Target(.seconds, IntRange(30, 45)), planned: IntRange(2, 3), block: 1, [(0, 40), (0, 35)]),
        ])
    }

    @Test func everyLiftComesInTheWorkoutsOrderWithItsSuperset() throws {
        let lifts = try lineup()
        #expect(lifts.map(\.exercise) == ["squat", "pulldown", "plank"])
        #expect(lifts.map(\.block) == [0, 0, 1])
        #expect(lifts.map(\.sets) == [IntRange(3), IntRange(2), IntRange(2, 3)])
        #expect(lifts.map(\.target) == [squatTarget, pulldownTarget, Target(.seconds, IntRange(30, 45))])
        // A plank loads with nothing.
        #expect(lifts.map(\.loadedWith) == [.pin, .pin, nil])
    }

    @Test func aLiftNeverDoneHasNoWeight() throws {
        #expect(try lineup().allSatisfy { $0.load == TodaysLoad(weight: nil) })
    }

    @Test func onlyALiftThatGoesUpTodaySaysByHowMuch() throws {
        let loads = try lineup(history: [lastTime]).map(\.load)
        #expect(loads == [TodaysLoad(weight: 105, change: 5), TodaysLoad(weight: 80), TodaysLoad(weight: 0)])
    }

    @Test func yourStepAtThisGymIsTheOneItAdds() throws {
        let squat = try #require(try lineup(history: [lastTime], steps: ["squat": 2.5]).first)
        #expect(squat.load == TodaysLoad(weight: 102.5, change: 2.5))
    }

    @Test func aLighterWeekHasFewerSetsAndNothingGoesUp() throws {
        let lifts = try lineup(week: "lighter", picked: true, history: [lastTime])
        #expect(lifts.map(\.sets.high) == [2, 2, 2])
        #expect(lifts[0].load == TodaysLoad(weight: 90))
        #expect(lifts.allSatisfy { $0.load.change == nil })
    }

    @Test func platesFollowTheSessionsThatCountedOneSide() throws {
        let plates = session(monday.adding(days: 2), exercises: [logged(with: .plates, [(45, 8), (45, 7), (45, 6)])])
        let squat = try #require(try lineup(history: [lastTime, plates], loads: ["squat": .plates]).first)
        #expect(squat.loadedWith == .plates)
        #expect(squat.load == TodaysLoad(weight: 45))
    }

    @Test func theBackupGymsSubstituteIsReadLikeAnyWorkout() throws {
        let lifts = try lineup("home-a", history: [
            session(monday, workout: "home-a", exercises: [
                logged("db-press", Target(.reps, IntRange(8, 12)), [(40, 12), (40, 12), (40, 12)]),
            ]),
        ])
        #expect(lifts.map(\.exercise) == ["db-press"])
        #expect(lifts[0].loadedWith == .dumbbell)
        #expect(lifts[0].load == TodaysLoad(weight: 45, change: 5))
    }

    @Test func aKeptSwapIsTheLiftToLoadFor() throws {
        let program = try TestPlan.program {
            $0.replacingOccurrences(
                of: #""exercise": "pulldown", "sets": 2,"#,
                with: #""exercise": "pulldown", "swaps": ["assisted-pull-up"], "sets": 2,"#
            )
        }
        let kept = KeptSwap(workout: "a", gym: "main", exercise: "pulldown", swap: "assisted-pull-up")
        let history = [session(monday, "c", exercises: [logged("assisted-pull-up", assistTarget, [(40, 10)])])]
        let lifts = try lineup(in: program.applying(keptSwaps: [kept], gym: "main"), history: history)
        #expect(lifts.map(\.exercise) == ["squat", "assisted-pull-up", "plank"])
        #expect(lifts[1].target == pulldownTarget)
        // From another target, as it is.
        #expect(lifts[1].load == TodaysLoad(weight: 40))
    }

    @Test func anAssistMachineGoesUpByTakingHelpAway() throws {
        func load(after help: Double) throws -> TodaysLoad? {
            let done = logged("assisted-pull-up", assistTarget, [(help, 10), (help, 10), (help, 10)])
            return try lineup("c", history: [session(monday, "c", exercises: [done])]).first?.load
        }
        #expect(try load(after: 40) == TodaysLoad(weight: 35, change: -5))
        // With no help left there's nothing to take away.
        #expect(try load(after: 0) == TodaysLoad(weight: 0))
    }

    @Test func theNextSetFollowsTheOneBefore() throws {
        let engine = try TestPlan.engine()
        let squat = try engine.exerciseNamed("squat")
        func load(after sets: [LoggedSet]) throws -> TodaysLoad {
            engine.todaysLoad(
                for: squat, target: squatTarget, week: try engine.week("normal"), step: 5, after: sets, history: [lastTime]
            )
        }
        #expect(try load(after: [LoggedSet(weight: 105, count: 6)]) == TodaysLoad(weight: 105, change: 5))
        #expect(try load(after: [LoggedSet(weight: 95, count: 8)]) == TodaysLoad(weight: 95))
    }

    @Test func aLoggedLiftSaysWhereItStands() {
        func state(_ sets: [(Double, Int)], skipped: Int = 0) -> SessionLift.State {
            var entry = logged(sets)
            entry.skippedSets = skipped
            return entry.state
        }
        #expect(state([]) == .toDo)
        #expect(state([(100, 8)]) == .halfDone(setsLeft: 2))
        #expect(state([(100, 8)], skipped: 2) == .finished)
        #expect(state([(100, 8), (100, 8), (100, 8)]) == .finished)
        #expect(state([], skipped: 3) == .skipped)
    }
}
