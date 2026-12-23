import Testing
@testable import CoreEngine

struct ExerciseHistoryTests {
    private func squats(_ sessions: [LoggedSession], step: Double = 5) throws -> ExerciseHistory {
        let engine = try TestPlan.engine()
        return engine.exerciseHistory(
            for: try engine.exerciseNamed("squat"), target: squatTarget, step: step, history: sessions
        )
    }

    /// Weekly squats, each session's sets written as (weight, count).
    private func weekly(_ sessions: [[(Double, Int)]]) -> [LoggedSession] {
        sessions.enumerated().map { index, sets in
            session(day(2026, 10, 5).adding(days: 7 * index), exercises: [logged(sets)])
        }
    }

    // MARK: The climb

    @Test func theClimbRunsFromTheFirstSessionToTheLast() throws {
        let history = try squats(weekly([
            [(100, 8), (100, 8), (100, 8)],
            [(105, 7), (105, 6), (105, 6)],
            [(105, 8), (105, 8), (105, 8)],
            [(110, 8), (110, 8), (110, 8)],
        ]))
        #expect(history.entries.map(\.weight) == [100, 105, 105, 110])
        #expect(history.gain == 10)
        #expect(history.stepsUp == 2)
        #expect(history.next?.weight == 115)
    }

    @Test func eachSessionIsComparedWithTheOneBefore() throws {
        let history = try squats(weekly([
            [(100, 8), (100, 6)], [(100, 8), (100, 7)], [(105, 6), (105, 6)],
        ]))
        #expect(history.entries.map(\.weightChange) == [nil, 0, 5])
        #expect(history.entries.map(\.finalChange) == [nil, 1, -1])
        #expect(history.entries.map(\.isNewWeight) == [false, false, true])
    }

    @Test func oneSessionHasNothingToCompare() throws {
        let history = try squats(weekly([[(100, 7), (100, 7), (100, 7)]]))
        #expect(history.gain == nil)
        #expect(history.stepsUp == 0)
        #expect(history.next?.weight == 100)
    }

    @Test func aDropInWeightIsNoStepUp() throws {
        let history = try squats(weekly([[(110, 5)], [(110, 5)], [(100, 7)], [(105, 7)]]))
        #expect(history.gain == -5)
        #expect(history.stepsUp == 1)
    }

    @Test func lessHelpIsAClimb() throws {
        let engine = try TestPlan.engine()
        let target = Target(.reps, IntRange(6, 10))
        let sessions = [(60.0, 10), (55.0, 10), (50.0, 7)].enumerated().map { index, set in
            session(day(2026, 10, 5).adding(days: 7 * index), "c", exercises: [
                logged("assisted-pull-up", target, Array(repeating: set, count: 3)),
            ])
        }
        let history = engine.exerciseHistory(
            for: try engine.exerciseNamed("assisted-pull-up"), target: target, step: 5, history: sessions
        )
        #expect(history.gain == 10)
        #expect(history.stepsUp == 2)
        #expect(!history.isUnloaded)
    }

    @Test func bodyweightWithNothingAddedIsUnloaded() throws {
        let engine = try TestPlan.engine()
        let target = Target(.seconds, IntRange(30, 45))
        func planks(_ weight: Double) throws -> ExerciseHistory {
            engine.exerciseHistory(
                for: try engine.exerciseNamed("plank"), target: target, step: 5,
                history: [session(day(2026, 10, 5), exercises: [logged("plank", target, [(weight, 40)])])]
            )
        }
        #expect(try planks(0).isUnloaded)
        #expect(try !planks(10).isUnloaded)
    }

    @Test func aLiftWithoutWeightClimbsInItsFinalSet() throws {
        let engine = try TestPlan.engine()
        let target = Target(.reps, IntRange(8, 15))
        let sessions = [[10, 8], [10, 10], [12, 9], [12, 9], [12, 12]].enumerated().map { index, counts in
            session(day(2026, 10, 5).adding(days: 7 * index), exercises: [
                logged("plank", target, counts.map { (0, $0) }),
            ])
        }
        let history = engine.exerciseHistory(
            for: try engine.exerciseNamed("plank"), target: target, step: 5, history: sessions
        )
        #expect(history.countGain == 4)
        // 8, 10, 9, 9, 12: up twice.
        #expect(history.countStepsUp == 2)
        #expect(history.stepsUp == 0)
        #expect(try squats(weekly([[(100, 8)]])).countGain == nil)
    }

    // MARK: What counts

    @Test func aPickedWeekShowsButNeverMovesTheClimb() throws {
        var sessions = weekly([[(100, 8), (100, 8)], [(90, 8), (90, 8)], [(105, 7), (105, 7)]])
        sessions[1].pickedWeek = true
        sessions[1].weekType = "lighter"
        let history = try squats(sessions)
        #expect(history.entries.map(\.isPickedWeek) == [false, true, false])
        #expect(history.entries[1].weightChange == nil)
        #expect(history.entries[2].weightChange == 5)
        #expect(history.climb.map(\.weight) == [100, 105])
        #expect(history.stepsUp == 1)
    }

    @Test func otherTargetsAndEmptyExercisesStayOut() throws {
        let other = Target(.reps, IntRange(10, 12))
        let history = try squats([
            session(day(2026, 10, 5), exercises: [logged("squat", other, [(80, 12)])]),
            session(day(2026, 10, 7), exercises: [logged([]), logged("plank", other, [(0, 12)])]),
            session(day(2026, 10, 9), exercises: [logged([(100, 7)])]),
        ])
        #expect(history.entries.map(\.weight) == [100])
    }

    @Test func aNewTargetStartsFromTheLatestWeightAtAnother() throws {
        let other = Target(.reps, IntRange(10, 12))
        let history = try squats([
            session(day(2026, 10, 5), exercises: [logged("squat", other, [(80, 12), (80, 12), (80, 12)])]),
        ])
        #expect(history.entries.isEmpty)
        #expect(history.next?.reason == .fromOtherTarget)
        #expect(history.next?.weight == 80)
    }

    @Test func platesAndAPinNeverShareAClimb() throws {
        func done(_ week: Int, _ loadedWith: Exercise.LoadedWith?, _ weight: Double) -> LoggedSession {
            session(day(2026, 10, 5).adding(days: 7 * week), exercises: [logged(with: loadedWith, [(weight, 7)])])
        }
        let pin = [done(0, .pin, 180), done(1, .pin, 185)]
        let plates = [done(2, .plates, 90), done(3, .plates, 95)]

        let switched = try squats(pin + plates)
        #expect(switched.loadedWith == .plates)
        #expect(switched.entries.map(\.weight) == [90, 95])
        #expect(switched.entries.map(\.weightChange) == [nil, 5])
        #expect(switched.next?.weight == 95)

        // Back on the pin, its own climb goes on.
        let back = try squats(pin + plates + [done(4, .pin, 190)])
        #expect(back.loadedWith == .pin)
        #expect(back.entries.map(\.weight) == [180, 185, 190])
        #expect(back.gain == 10)
    }

    @Test func aLighterWeekDoesntChangeHowTheClimbCounts() throws {
        var sessions = weekly([[(100, 7)], [(45, 7)]])
        sessions[0].exercises[0].loadedWith = .pin
        sessions[1].exercises[0].loadedWith = .plates
        sessions[1].pickedWeek = true
        let history = try squats(sessions)
        #expect(history.loadedWith == .pin)
        #expect(history.entries.map(\.weight) == [100])
    }

    @Test func sessionsFromBeforeTheAppKeptItStayInTheClimb() throws {
        var sessions = weekly([[(90, 7)], [(95, 7)]])
        sessions[1].exercises[0].loadedWith = .plates
        #expect(try squats(sessions).entries.map(\.weight) == [90, 95])
        #expect(try squats([]).loadedWith == .pin)
    }

    @Test func anExerciseThePlanDroppedHasNoNextTime() throws {
        // Workout A does planks where it did squats, and nothing offers squats.
        let engine = try TestPlan.engine {
            $0.replacingOccurrences(of: #""exercise": "squat""#, with: #""exercise": "plank""#)
        }
        let squat = try TestPlan.engine().exerciseNamed("squat")
        let done = weekly([[(100, 8), (100, 8)], [(105, 8), (105, 8)]])
        let history = engine.exerciseHistory(for: squat, target: squatTarget, step: 5, history: done)
        #expect(history.entries.map(\.weight) == [100, 105])
        #expect(history.gain == 5)
        #expect(history.next == nil)
        #expect(engine.targets(for: "squat", history: done) == [squatTarget])
        #expect(engine.workouts(with: "squat", at: squatTarget).isEmpty)
    }

    @Test func aSwapIsStillInThePlan() throws {
        let engine = try TestPlan.engine {
            $0.replacingOccurrences(
                of: #""exercise": "squat", "sets": 3, "reps": [6, 8] }"#,
                with: #""exercise": "plank", "sets": 3, "reps": [6, 8], "swaps": ["squat"] }"#
            )
        }
        #expect(engine.program.uses("squat"))
        let history = engine.exerciseHistory(
            for: try engine.exerciseNamed("squat"), target: squatTarget, step: 5,
            history: weekly([[(100, 7), (100, 7)]])
        )
        #expect(history.next?.weight == 100)
    }

    @Test func aFailedSetAnywhereMarksTheSession() throws {
        let history = try squats(weekly([[(100, 5), (100, 8)], [(100, 6), (100, 6)]]))
        #expect(history.entries.map(\.hasFailedSet) == [true, false])
        #expect(history.entries.map(\.finalCount) == [8, 6])
    }

    // MARK: Beads

    @Test func aBeadFillsAcrossTheRange() {
        let target = Target(.reps, IntRange(10, 12))
        #expect(target.fill(9) == 0)
        #expect(abs(target.fill(10) - 1.0 / 3) < 1e-9)
        #expect(abs(target.fill(11) - 2.0 / 3) < 1e-9)
        #expect(target.fill(12) == 1)
        #expect(target.fill(20) == 1)
    }

    @Test func aOneNumberTargetFillsBetweenItsOwnMarks() {
        // 15 reps fails below 12 and tops out from 13.
        let target = Target(.reps, IntRange(15))
        #expect(target.fill(11) == 0)
        #expect(target.fill(12) == 0.5)
        #expect(target.fill(13) == 1)
    }

    // MARK: Targets

    @Test func targetsComeInThePlansOrderThenOldOnesLatestFirst() throws {
        let engine = try TestPlan.engine()
        let fifteen = Target(.reps, IntRange(15))
        let eightToTwelve = Target(.reps, IntRange(8, 12))
        let old = Target(.reps, IntRange(5))
        let older = Target(.reps, IntRange(20))
        let sessions = [older, old, eightToTwelve].enumerated().map { index, target in
            session(day(2026, 10, 5).adding(days: index), exercises: [logged("db-press", target, [(50, 10)])])
        }
        #expect(engine.targets(for: "db-press", history: []) == [fifteen, eightToTwelve])
        #expect(engine.targets(for: "db-press", history: sessions) == [fifteen, eightToTwelve, old, older])
        #expect(engine.targets(for: "nothing", history: sessions).isEmpty)
    }

    @Test func aTargetKnowsItsWorkouts() throws {
        let engine = try TestPlan.engine()
        let eightToTwelve = Target(.reps, IntRange(8, 12))
        #expect(engine.workouts(with: "db-press", at: eightToTwelve).map(\.id) == ["home-a", "upper"])
        #expect(engine.workouts(with: "db-press", at: squatTarget).isEmpty)
    }
}
