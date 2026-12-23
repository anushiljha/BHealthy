import Testing
@testable import CoreEngine

struct TodayTests {
    let monday = day(2026, 1, 5)

    func card(
        history: [LoggedSession] = [],
        open: LoggedSession? = nil,
        on today: Day,
        gym: String = "main",
        pick: WeekPick? = nil,
        answer: RestartAnswer? = nil,
        steps: [String: Double] = [:]
    ) throws -> TodayCard {
        let engine = try TestPlan.engine()
        let input = TodayInput(
            phase: try #require(engine.program.phase("three-day")),
            gym: try #require(engine.program.gym(gym)),
            history: history,
            openSession: open,
            today: today,
            pick: pick,
            restartAnswer: answer,
            steps: steps
        )
        return engine.today(input)
    }

    func week(_ number: Int, _ type: String, picked: Bool = false) throws -> PlanWeek {
        let program = try TestPlan.program()
        return PlanWeek(number: number, type: try #require(program.weekType(type)), isPicked: picked)
    }

    /// Workout A with every set at the top of its target: squats at 8, pulldowns at 12.
    func topSession(_ day: Day, squat: Double = 100) -> LoggedSession {
        session(day, "a", exercises: [
            logged([(squat, 8), (squat, 8), (squat, 8)]),
            logged("pulldown", Target(.reps, IntRange(10, 12)), planned: IntRange(2), [(80, 11), (80, 10)]),
        ])
    }

    @Test func aFirstDayIsReadyForTheFirstWorkout() throws {
        let expected = UpNext(rotationWorkout: "a", workout: "a", week: try week(1, "ease-in"), pick: nil)
        #expect(try card(on: monday) == .ready(expected))
    }

    @Test func anOpenSessionComesBeforeEverythingElse() throws {
        let open = session(monday.adding(days: 9), "b")
        let history = [topSession(monday)]
        let expected = TodayCard.sessionOpen(open, week: try week(2, "normal"))
        #expect(try card(history: history, open: open, on: monday.adding(days: 9)) == expected)
    }

    @Test func anOpenSessionForAnEarlierDayIsInThatDaysWeek() throws {
        let open = session(monday.adding(days: 13), "b")
        let expected = TodayCard.sessionOpen(open, week: try week(2, "normal"))
        #expect(try card(history: [topSession(monday)], open: open, on: monday.adding(days: 14)) == expected)
    }

    @Test func aSecondWorkoutInADayIsTheOneThatShows() throws {
        let second = session(monday, "c")
        guard case .doneToday(let today) = try card(history: [topSession(monday), second], on: monday) else {
            Issue.record("Expected the done-today card.")
            return
        }
        #expect(today.session == second)
        #expect(today.next.rotationWorkout == "b")
    }

    @Test func aGymsSubstituteIsWhatStarts() throws {
        guard case .ready(let next) = try card(on: monday, gym: "home") else {
            Issue.record("Expected the ready card.")
            return
        }
        #expect(next.rotationWorkout == "a")
        #expect(next.workout == "home-a")
    }

    @Test func aPickedWeekShowsWithItsSessionsLeft() throws {
        let pick = WeekPick(type: "lighter", sessionsLeft: 2)
        guard case .ready(let next) = try card(history: [topSession(monday)], on: monday.adding(days: 2), pick: pick) else {
            Issue.record("Expected the ready card.")
            return
        }
        #expect(next.pick == pick)
        #expect(next.week == (try week(1, "lighter", picked: true)))
    }

    @Test func aSessionFinishedTodayShowsWhatGoesUp() throws {
        let done = topSession(monday)
        guard case .doneToday(let today) = try card(history: [done], on: monday) else {
            Issue.record("Expected the done-today card.")
            return
        }
        #expect(today.session == done)
        // The session's own week type, not the calendar's easing-in week.
        #expect(today.week == (try week(1, "normal")))
        // Squats reached the top of 6–8 on every set; pulldowns didn't reach 12.
        #expect(today.goingUp == [StepUp(exercise: "squat", weight: 105, change: 5)])
        #expect(today.next.rotationWorkout == "b")
    }

    @Test func goingUpUsesYourStepAtThisGym() throws {
        guard case .doneToday(let today) = try card(history: [topSession(monday)], on: monday, steps: ["squat": 2.5]) else {
            Issue.record("Expected the done-today card.")
            return
        }
        #expect(today.goingUp == [StepUp(exercise: "squat", weight: 102.5, change: 2.5)])
    }

    @Test func goingUpCountsPlatesTheWayTheyWereLogged() throws {
        let done = session(monday, exercises: [logged(with: .plates, [(90, 8), (90, 8), (90, 8)])])
        guard case .doneToday(let today) = try card(history: [done], on: monday) else {
            Issue.record("Expected the done-today card.")
            return
        }
        #expect(today.goingUp == [StepUp(exercise: "squat", weight: 95, change: 5)])
    }

    @Test func anAssistMachineGoesUpByTakingHelpAway() throws {
        let done = session(monday, "c", exercises: [
            logged("assisted-pull-up", Target(.reps, IntRange(6, 10)), [(40, 10), (40, 10), (40, 10)]),
        ])
        guard case .doneToday(let today) = try card(history: [done], on: monday) else {
            Issue.record("Expected the done-today card.")
            return
        }
        #expect(today.goingUp == [StepUp(exercise: "assisted-pull-up", weight: 35, change: -5)])
    }

    @Test func nothingGoesUpWhenALighterWeekComesNext() throws {
        let pick = WeekPick(type: "lighter", sessionsLeft: 2)
        guard case .doneToday(let today) = try card(history: [topSession(monday)], on: monday, pick: pick) else {
            Issue.record("Expected the done-today card.")
            return
        }
        #expect(today.goingUp.isEmpty)
    }

    @Test func yesterdaysSessionLeavesTodayReady() throws {
        guard case .ready(let next) = try card(history: [topSession(monday)], on: monday.adding(days: 1)) else {
            Issue.record("Expected the ready card.")
            return
        }
        #expect(next.rotationWorkout == "b")
    }

    @Test func aBreakAsksBeforeStartingAndTheAnswerPicksTheWorkout() throws {
        let history = [topSession(monday)]
        let later = monday.adding(days: 10)
        let carryOn = UpNext(rotationWorkout: "b", workout: "b", week: try week(2, "ease-in"), pick: nil)
        let question = RestartQuestion(daysSinceLastSession: 10, rotationWorkout: "a", workout: "a")

        #expect(try card(history: history, on: later) == .restart(question, carryOn: carryOn))
        #expect(try card(history: history, on: later, answer: .carryOn) == .ready(carryOn))
        let startOver = UpNext(rotationWorkout: "a", workout: "a", week: try week(2, "ease-in"), pick: nil)
        #expect(try card(history: history, on: later, answer: .startOver) == .ready(startOver))
    }

    @Test func aSessionCountsItsSets() {
        let workout = session(monday, "a", exercises: [
            logged(planned: IntRange(2, 3), [(100, 8), (100, 5)]),
            logged("plank", Target(.seconds, IntRange(30, 45)), planned: IntRange(2, 3), [(0, 40)]),
        ])
        #expect(workout.loggedSetCount == 3)
        // 5 squats is under the fail mark of 6–8.
        #expect(workout.failedSetCount == 1)
        #expect(workout.plannedSetCount == 6)
    }

    @Test func aSkippedSetComesOffTheTotal() {
        var workout = session(monday, "a", exercises: [
            logged(planned: IntRange(3), [(100, 8)]),
            logged("plank", Target(.seconds, IntRange(30, 45)), planned: IntRange(2, 3), []),
        ])
        workout.exercises[0].skippedSets = 2
        workout.exercises[1].skippedSets = 3
        #expect(workout.loggedSetCount == 1)
        #expect(workout.plannedSetCount == 1)
    }

    @Test func aWorkoutsLetter() throws {
        let program = try TestPlan.program()
        #expect(try #require(program.workout("a")).letter == "A")
        #expect(try #require(program.workout("home-a")).letter == "A")
        #expect(try #require(program.workout("upper")).letter == "U")
        #expect(Workout.blockLetter(0) == "A")
        #expect(Workout.blockLetter(2) == "C")
    }
}
