import Testing
@testable import CoreEngine

struct TrainListsTests {
    private let eightToTwelve = Target(.reps, IntRange(8, 12))
    private let fifteen = Target(.reps, IntRange(15))

    private func list(
        phase: String = "three-day",
        steps: [String: Double] = [:],
        dropped: [Exercise] = [],
        _ history: [LoggedSession] = [],
        edit: (String) -> String = { $0 }
    ) throws -> [ExerciseGroup] {
        let engine = try TestPlan.engine(edit)
        return engine.exerciseList(
            in: try #require(engine.program.phase(phase)), steps: steps, dropped: dropped, history: history
        )
    }

    private func row(_ exercise: String, in groups: [ExerciseGroup]) throws -> ExerciseRow {
        try #require(groups.flatMap(\.rows).first { $0.exercise == exercise })
    }

    /// The test plan with a swap for the squat that no workout asks for, and one
    /// that Workout B does.
    private func withSwaps(_ json: String) -> String {
        json
            .replacingOccurrences(
                of: #""exercise": "squat", "sets": 3, "reps": [6, 8] },"#,
                with: #""exercise": "squat", "sets": 3, "reps": [6, 8], "swaps": ["leg-press", "db-press"] },"#
            )
            .replacingOccurrences(
                of: #"{ "id": "plank","#,
                with: #"{ "id": "leg-press", "name": "Leg press", "load": "total" }, { "id": "plank","#
            )
    }

    // MARK: Groups

    @Test func eachExerciseComesOnceUnderItsFirstWorkout() throws {
        let groups = try list()
        // Home A, Upper and Lower only repeat exercises already listed.
        #expect(groups.map(\.workout) == ["a", "b", "c"])
        #expect(groups.map { $0.rows.map(\.exercise) } == [
            ["squat", "pulldown", "plank"], ["db-press"], ["assisted-pull-up"],
        ])
        #expect(groups[1].rows[0].name == "Dumbbell press")
    }

    @Test func thePhaseYoureInComesFirst() throws {
        let groups = try list(phase: "two-day")
        #expect(groups.map(\.workout) == ["upper", "lower", "a", "c"])
        #expect(groups[2].rows.map(\.exercise) == ["pulldown", "plank"])
    }

    @Test func aGymsWorkoutsFollowTheRotation() throws {
        // Workout B does planks here, so only Home A and Upper press.
        let groups = try list(edit: {
            $0.replacingOccurrences(
                of: #""exercise": "db-press", "sets": 3, "reps": 15, "rir": 2"#,
                with: #""exercise": "plank", "sets": 3, "seconds": 30"#
            )
        })
        #expect(groups.map(\.workout) == ["a", "c", "home-a"])
        #expect(groups[2].rows.map(\.exercise) == ["db-press"])
    }

    @Test func aSwapIsListedOnceDone() throws {
        #expect(try list(edit: withSwaps)[0].rows.map(\.exercise) == ["squat", "pulldown", "plank"])

        let done = [session(day(2026, 12, 14), exercises: [
            logged("leg-press", squatTarget, [(200, 8)]), logged("db-press", squatTarget, [(40, 8)]),
        ])]
        let groups = try list(done, edit: withSwaps)
        #expect(groups[0].rows.map(\.exercise) == ["squat", "leg-press", "pulldown", "plank"])
        // Workout B asks for this one itself, so it stays there.
        #expect(groups[1].rows.map(\.exercise) == ["db-press"])
    }

    @Test func whatNoWorkoutHasAnyMoreComesLastLatestFirst() throws {
        let plan = try TestPlan.program {
            $0.replacingOccurrences(
                of: #"{ "id": "plank","#,
                with: #"{ "id": "old-row", "name": "Old row", "load": "total" }, { "id": "plank","#
            )
        }
        let oldRow = try #require(plan.exercise("old-row"))
        // Still among the plan's exercises, but in no workout.
        let unused = { (json: String) in
            json.replacingOccurrences(
                of: #"{ "id": "plank","#,
                with: #"{ "id": "curl", "name": "Curl", "load": "per_hand" }, { "id": "plank","#
            )
        }
        let done = [
            session(day(2026, 12, 14), exercises: [logged("old-row", eightToTwelve, [(90, 10)])]),
            session(day(2026, 12, 16), exercises: [logged("curl", eightToTwelve, [(25, 10)])]),
            // Laid out but never done, so there's nothing to show.
            session(day(2026, 12, 18), exercises: [logged("never", eightToTwelve, [])]),
        ]
        let groups = try list(dropped: [oldRow], done, edit: unused)
        #expect(groups.last?.workout == nil)
        #expect(groups.last?.rows.map(\.name) == ["Curl", "Old row"])
        #expect(groups.last?.rows.map(\.weight) == [25, 90])

        // Nothing done, nothing to list.
        #expect(try list(dropped: [oldRow], edit: unused).map(\.workout) == ["a", "b", "c"])
    }

    // MARK: Rows

    @Test func anExerciseNotStartedHasNoWeight() throws {
        let squat = try row("squat", in: try list())
        #expect(squat.weight == nil)
        #expect(squat.history.gain == nil)
        #expect(squat.target == squatTarget)
    }

    @Test func aRowShowsTheTargetLastDoneAt() throws {
        let groups = try list([
            session(day(2026, 12, 7), "b", exercises: [logged("db-press", fifteen, [(30, 15)])]),
            session(day(2026, 12, 9), workout: "home-a", exercises: [logged("db-press", eightToTwelve, [(40, 12)])]),
            session(day(2026, 12, 14), workout: "home-a", exercises: [logged("db-press", eightToTwelve, [(45, 9)])]),
            // Skipped here, so it changes nothing.
            session(day(2026, 12, 16), "b", exercises: [logged("db-press", fifteen, []), logged([(100, 8)])]),
        ])
        let press = try row("db-press", in: groups)
        #expect(press.target == eightToTwelve)
        #expect(press.weight == 45)
        #expect(press.history.gain == 5)
    }

    @Test func aLighterWeekDoesntLowerTheWeight() throws {
        let ordinary = session(day(2026, 12, 7), exercises: [logged([(100, 8)])])
        let lighter = session(day(2026, 12, 14), weekType: "lighter", picked: true, exercises: [logged([(90, 8)])])
        #expect(try row("squat", in: try list([ordinary, lighter])).weight == 100)
        #expect(try row("squat", in: try list([lighter])).weight == 90)
    }

    @Test func yourStepShapesWhatComesNext() throws {
        let done = [session(day(2026, 12, 7), exercises: [logged([(100, 8), (100, 8), (100, 8)])])]
        #expect(try row("squat", in: try list(done)).history.next?.weight == 105)
        #expect(try row("squat", in: try list(steps: ["squat": 2.5], done)).history.next?.weight == 102.5)
    }

    // MARK: Sessions

    @Test func aSessionIsSummedUp() throws {
        let program = try TestPlan.program()
        let logged = session(day(2026, 12, 14), exercises: [
            logged([(100, 8), (100, 5)]), logged("plank", Target(.seconds, IntRange(30, 45)), [(0, 20)]),
        ])
        #expect(program.summary(of: logged, gym: "main", minutes: 52) == SessionSummary(
            day: day(2026, 12, 14), letter: "A", workout: "A", gym: nil, minutes: 52, sets: 3, failedSets: 2
        ))
    }

    @Test func aSubstituteKeepsTheLetterItStoodInFor() throws {
        let program = try TestPlan.program()
        let summary = program.summary(
            of: session(day(2026, 12, 14), workout: "home-a"), gym: "home", minutes: 40
        )
        #expect(summary.letter == "A")
        #expect(summary.workout == "Home A")
        #expect(summary.gym == "Home")
    }
}
