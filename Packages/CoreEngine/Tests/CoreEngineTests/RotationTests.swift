import Testing
@testable import CoreEngine

struct RotationTests {
    let monday = day(2026, 1, 5)

    func upNext(
        after history: [LoggedSession],
        on today: Day,
        phase: String = "three-day",
        gym: String = "main"
    ) throws -> NextWorkout {
        let engine = try TestPlan.engine()
        let phase = try #require(engine.program.phase(phase))
        let gym = try #require(engine.program.gym(gym))
        return engine.nextWorkout(in: phase, at: gym, history: history, today: today)
    }

    @Test func startsAtTheFirstWorkout() throws {
        let next = try upNext(after: [], on: monday)
        #expect(next == NextWorkout(rotationWorkout: "a", workout: "a", restart: nil))
    }

    @Test func followsTheRotationAndWrapsAround() throws {
        #expect(try upNext(after: [session(monday, "a")], on: monday.adding(days: 2)).rotationWorkout == "b")
        #expect(try upNext(after: [session(monday, "b")], on: monday.adding(days: 2)).rotationWorkout == "c")
        #expect(try upNext(after: [session(monday, "c")], on: monday.adding(days: 2)).rotationWorkout == "a")
    }

    @Test func runsTheGymsSubstituteAndCountsItAsTheEntryItReplaced() throws {
        let atHome = try upNext(after: [], on: monday, gym: "home")
        #expect(atHome.rotationWorkout == "a")
        #expect(atHome.workout == "home-a")

        let afterSubstitute = [session(monday, "a", workout: "home-a")]
        let next = try upNext(after: afterSubstitute, on: monday.adding(days: 2), gym: "home")
        #expect(next == NextWorkout(rotationWorkout: "b", workout: "b", restart: nil))
    }

    @Test func goesBackToTheStartWhenTheLastWorkoutLeftThePlan() throws {
        let next = try upNext(after: [session(monday, "retired")], on: monday.adding(days: 2))
        #expect(next.rotationWorkout == "a")
    }

    @Test func followsOnlyThisPhasesSessions() throws {
        let history = [
            session(monday, "a"),
            session(monday.adding(days: 2), "upper", phase: "two-day"),
        ]
        #expect(try upNext(after: history, on: monday.adding(days: 4)).rotationWorkout == "b")
        #expect(try upNext(after: history, on: monday.adding(days: 4), phase: "two-day").rotationWorkout == "lower")
    }

    @Test func ignoresSessionsWithoutSets() throws {
        let history = [session(monday, "a"), session(monday.adding(days: 1), "b", exercises: [])]
        #expect(try upNext(after: history, on: monday.adding(days: 2)).rotationWorkout == "b")
    }

    @Test func asksAboutRestartingOnlyAfterMoreThanSevenDays() throws {
        let history = [session(monday, "a")]
        let sameWeekdayNextWeek = try upNext(after: history, on: monday.adding(days: 7))
        #expect(sameWeekdayNextWeek.restart == nil)

        let dayAfter = try upNext(after: history, on: monday.adding(days: 8))
        #expect(dayAfter.rotationWorkout == "b")
        #expect(dayAfter.restart == RestartQuestion(daysSinceLastSession: 8, rotationWorkout: "a", workout: "a"))

        let atHome = try upNext(after: history, on: monday.adding(days: 8), gym: "home")
        #expect(atHome.restart?.workout == "home-a")
    }

    @Test func skipsTheQuestionWhenTheFirstWorkoutIsNextAnyway() throws {
        let next = try upNext(after: [session(monday, "c")], on: monday.adding(days: 20))
        #expect(next.rotationWorkout == "a")
        #expect(next.restart == nil)
    }

    @Test func measuresTheBreakFromTheLastSessionInAnyPhase() throws {
        let history = [
            session(monday, "a"),
            session(monday.adding(days: 9), "upper", phase: "two-day"),
        ]
        let next = try upNext(after: history, on: monday.adding(days: 12))
        #expect(next.rotationWorkout == "b")
        #expect(next.restart == nil)
    }

    @Test func usesThePlansOwnRestartDays() throws {
        let engine = try TestPlan.engine {
            $0.replacingOccurrences(of: #""units": "lb","#, with: #""units": "lb", "restart_after_days_off": 10,"#)
        }
        #expect(engine.program.restartDays == 10)
        let phase = try #require(engine.program.phase("three-day"))
        let gym = try #require(engine.program.gym("main"))
        let history = [session(monday, "a")]
        #expect(engine.nextWorkout(in: phase, at: gym, history: history, today: monday.adding(days: 10)).restart == nil)
        #expect(engine.nextWorkout(in: phase, at: gym, history: history, today: monday.adding(days: 11)).restart != nil)
    }
}
