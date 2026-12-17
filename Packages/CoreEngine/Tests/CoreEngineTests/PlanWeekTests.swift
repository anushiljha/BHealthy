import Testing
@testable import CoreEngine

struct PlanWeekTests {
    let monday = day(2026, 1, 5)

    @Test func isWeekOneBeforeAnySession() throws {
        let engine = try TestPlan.engine()
        let week = engine.planWeek(on: monday, history: [])
        #expect(week.number == 1)
        #expect(week.type.id == "ease-in")
        #expect(!week.isPicked)
    }

    @Test func startsWeekTwoSevenDaysAfterTheFirstSession() throws {
        let engine = try TestPlan.engine()
        let history = [session(monday)]
        #expect(engine.weekNumber(on: monday, history: history) == 1)
        #expect(engine.weekNumber(on: monday.adding(days: 6), history: history) == 1)
        #expect(engine.weekNumber(on: monday.adding(days: 7), history: history) == 2)
        #expect(engine.weekNumber(on: monday.adding(days: 14), history: history) == 3)
    }

    @Test func followsTheCalendarThenTheDefault() throws {
        let engine = try TestPlan.engine()
        let history = [session(monday)]
        #expect(engine.planWeek(on: monday.adding(days: 13), history: history).type.id == "ease-in")
        #expect(engine.planWeek(on: monday.adding(days: 14), history: history).type.id == "normal")
    }

    @Test func keepsCountingPastThePlansLength() throws {
        let engine = try TestPlan.engine()
        let week = engine.planWeek(on: monday.adding(days: 70), history: [session(monday)])
        #expect(week.number == 11)
        #expect(week.type.id == "normal")
    }

    @Test func countsFromTheEarliestSessionThatHasSets() throws {
        let engine = try TestPlan.engine()
        let empty = session(monday.adding(days: -30), exercises: [])
        let history = [empty, session(monday.adding(days: 7)), session(monday)]
        #expect(engine.weekNumber(on: monday.adding(days: 7), history: history) == 2)
    }

    @Test func treatsADayBeforeTheFirstSessionAsWeekOne() throws {
        let engine = try TestPlan.engine()
        #expect(engine.weekNumber(on: monday.adding(days: -3), history: [session(monday)]) == 1)
    }

    @Test func letsAPickedWeekWinWhileItLasts() throws {
        let engine = try TestPlan.engine()
        let pick = WeekPick(type: "lighter", sessionsLeft: 2)
        let week = engine.planWeek(on: monday, history: [session(monday)], pick: pick)
        #expect(week.type.id == "lighter")
        #expect(week.isPicked)

        let unknown = WeekPick(type: "gone", sessionsLeft: 1)
        let fallback = engine.planWeek(on: monday, history: [session(monday)], pick: unknown)
        #expect(fallback.type.id == "ease-in")
        #expect(!fallback.isPicked)
    }

    @Test func lastsOnePassThroughTheRotation() throws {
        let program = try TestPlan.program()
        let threeDay = try #require(program.phase("three-day"))
        let pick = WeekPick.start("lighter", in: threeDay)
        #expect(pick.sessionsLeft == 3)
        let afterOne = try #require(pick.afterSession())
        let afterTwo = try #require(afterOne.afterSession())
        #expect(afterTwo.sessionsLeft == 1)
        #expect(afterTwo.afterSession() == nil)

        let twoDay = try #require(program.phase("two-day"))
        #expect(WeekPick.start("lighter", in: twoDay).sessionsLeft == 2)
    }

    @Test func offersOnlyUnscheduledWeekTypesToPick() throws {
        let engine = try TestPlan.engine()
        #expect(engine.pickableWeekTypes.map(\.id) == ["lighter"])
    }
}
