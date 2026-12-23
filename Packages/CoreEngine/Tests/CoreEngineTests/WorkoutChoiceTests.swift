import Testing
@testable import CoreEngine

struct WorkoutChoiceTests {
    let monday = day(2026, 1, 5)

    func choices(
        on picked: Day,
        today: Day,
        history: [LoggedSession],
        gym: String = "main",
        pick: WeekPick? = nil,
        answer: RestartAnswer? = nil
    ) throws -> [WorkoutChoice] {
        let engine = try TestPlan.engine()
        return engine.workoutChoices(on: picked, TodayInput(
            phase: try #require(engine.program.phase("three-day")),
            gym: try #require(engine.program.gym(gym)),
            history: history,
            today: today,
            pick: pick,
            restartAnswer: answer
        ))
    }

    @Test func everyWorkoutIsThereWithTheNextOneMarked() throws {
        let history = [session(monday, "a"), session(monday.adding(days: 2), "c")]
        let today = monday.adding(days: 4)
        let choices = try choices(on: today, today: today, history: history)
        #expect(choices.map(\.upNext.rotationWorkout) == ["a", "b", "c"])
        #expect(choices.map(\.lastDone) == [monday, nil, monday.adding(days: 2)])
        #expect(choices.map(\.isNext) == [false, true, false])
    }

    @Test func anEarlierDayKnowsNothingOfTheDaysAfterIt() throws {
        // A on Monday and C on Wednesday, with Tuesday's workout still to add.
        let history = [session(monday, "a"), session(monday.adding(days: 2), "c")]
        let choices = try choices(on: monday.adding(days: 1), today: monday.adding(days: 3), history: history)
        #expect(choices.map(\.lastDone) == [monday, nil, nil])
        #expect(choices.map(\.isNext) == [false, true, false])
    }

    @Test func aDayWithAWorkoutCanTakeAnother() throws {
        let choices = try choices(on: monday, today: monday, history: [session(monday, "a")])
        #expect(choices.map(\.upNext.rotationWorkout) == ["a", "b", "c"])
        #expect(choices.map(\.isNext) == [false, true, false])
    }

    @Test func theGymsSubstituteIsWhatStarts() throws {
        let choices = try choices(on: monday, today: monday, history: [], gym: "home")
        #expect(choices.map(\.upNext.workout) == ["home-a", "b", "c"])
        #expect(choices.map(\.upNext.rotationWorkout) == ["a", "b", "c"])
    }

    @Test func aPickedWeekIsForTodayNotForAnEarlierDay() throws {
        let history = [session(monday, "a")]
        let today = monday.adding(days: 16)
        let pick = WeekPick(type: "lighter", sessionsLeft: 2)
        let now = try #require(try choices(on: today, today: today, history: history, pick: pick).first).upNext
        #expect(now.week.isPicked)
        #expect(now.week.type.id == "lighter")
        #expect(now.pick == pick)

        let earlier = try #require(
            try choices(on: monday.adding(days: 8), today: today, history: history, pick: pick).first
        ).upNext
        // That day's own week, which the plan still eases in.
        #expect(earlier.week.isPicked == false)
        #expect(earlier.week.number == 2)
        #expect(earlier.week.type.id == "ease-in")
        #expect(earlier.pick == nil)
    }

    @Test func startingOverAfterABreakMarksTheFirstWorkout() throws {
        let history = [session(monday, "a")]
        let today = monday.adding(days: 12)
        let asked = try choices(on: today, today: today, history: history)
        #expect(asked.map(\.isNext) == [false, true, false])
        let startedOver = try choices(on: today, today: today, history: history, answer: .startOver)
        #expect(startedOver.map(\.isNext) == [true, false, false])
    }
}
