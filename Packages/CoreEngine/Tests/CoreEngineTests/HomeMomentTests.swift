import Testing
@testable import CoreEngine

struct HomeMomentTests {
    let monday = day(2026, 1, 5)

    /// Squats and pulldowns both under their targets.
    let hard = [
        logged([(100, 4), (100, 4)]),
        logged("pulldown", Target(.reps, IntRange(10, 12)), [(80, 6)]),
    ]

    /// The moment `offset` days after `monday`, with a lift on each day in
    /// `lifts`. The days before `monday` are negative.
    func moment(
        on offset: Int, lifts: [Int], lastIsHard: Bool = false, isOpen: Bool = false, target: String? = nil
    ) throws -> HomeMoment {
        let engine = try TestPlan.engine {
            guard let target else { return $0 }
            return $0.replacing(#""units": "lb","#, with: #""units": "lb", "weekly_target": \#(target),"#)
        }
        var history = lifts.map { session(monday.adding(days: $0)) }
        if lastIsHard, let last = history.popLast() {
            history.append(session(last.day, exercises: hard))
        }
        let today = monday.adding(days: offset)
        return engine.homeMoment(TodayInput(
            phase: try #require(engine.program.phase("three-day")),
            gym: try #require(engine.program.gym("main")),
            history: history,
            openSession: isOpen ? session(today) : nil,
            today: today
        ))
    }

    // Each moment on its own. The target is 2 for good and 3 for full.

    @Test func eachMoment() throws {
        #expect(try moment(on: 0, lifts: [], isOpen: true) == .sessionOpen)
        #expect(try moment(on: 0, lifts: []) == .firstDay)
        #expect(try moment(on: 8, lifts: [0, 8]) == .firstOneBack)
        #expect(try moment(on: 2, lifts: [0, 2]) == .weekMade)
        #expect(try moment(on: 4, lifts: [0, 2, 4]) == .fullWeekMade)
        #expect(try moment(on: 0, lifts: [0]) == .doneToday)
        #expect(try moment(on: 8, lifts: [0]) == .backAfterBreak)
        #expect(try moment(on: 1, lifts: [0]) == .restDay)
        #expect(try moment(on: 2, lifts: [0], lastIsHard: true) == .afterHardSession)
        #expect(try moment(on: 0, lifts: [-3]) == .newWeek)
        #expect(try moment(on: 6, lifts: [-1]) == .outOfReach)
        #expect(try moment(on: 2, lifts: [0]) == .nearlyThere)
        #expect(try moment(on: 4, lifts: [0, 2]) == .goodWeek)
        #expect(try moment(on: 6, lifts: [0, 2, 4]) == .fullWeek)
        #expect(try moment(on: 2, lifts: [-3]) == .anyOtherDay)
    }

    // Each pair where both fit, and the higher one must win.

    @Test func anOpenSessionWinsOverEverything() throws {
        for lifts in [[], [0], [0, 2], [-9]] {
            #expect(try moment(on: 2, lifts: lifts, isOpen: true) == .sessionOpen)
        }
    }

    @Test func aComebackWinsOverTheWeekItMakes() throws {
        #expect(try moment(on: 8, lifts: [0, 8], target: #"{ "floor": 1, "full": 2 }"#) == .firstOneBack)
        #expect(try moment(on: 8, lifts: [0, 8], target: #"{ "floor": 1, "full": 1 }"#) == .firstOneBack)
    }

    @Test func aGoodWeekWinsWhenItIsAlsoAFullOne() throws {
        #expect(try moment(on: 2, lifts: [0, 2], target: #"{ "floor": 2, "full": 2 }"#) == .weekMade)
    }

    @Test func aLiftPastFullIsOrdinary() throws {
        #expect(try moment(on: 5, lifts: [0, 2, 4, 5]) == .doneToday)
    }

    @Test func aBreakWinsOverAHardSessionAndANewWeek() throws {
        #expect(try moment(on: 9, lifts: [0], lastIsHard: true) == .backAfterBreak)
        #expect(try moment(on: 7, lifts: [-2]) == .backAfterBreak)
        // Exactly the plan's days off isn't a break.
        #expect(try moment(on: 7, lifts: [0]) == .newWeek)
    }

    @Test func aRestDayWinsOverTheWeek() throws {
        #expect(try moment(on: 1, lifts: [0], lastIsHard: true) == .restDay)
        #expect(try moment(on: 0, lifts: [-1]) == .restDay)
        #expect(try moment(on: 6, lifts: [5]) == .restDay)
        #expect(try moment(on: 3, lifts: [0, 2]) == .restDay)
    }

    @Test func aHardSessionWinsOverTheWeek() throws {
        #expect(try moment(on: 0, lifts: [-3], lastIsHard: true) == .afterHardSession)
        #expect(try moment(on: 6, lifts: [0, 2, 4], lastIsHard: true) == .afterHardSession)
    }

    @Test func aNewWeekWinsOverOneLiftToGo() throws {
        #expect(try moment(on: 0, lifts: [-3], target: #"{ "floor": 1, "full": 2 }"#) == .newWeek)
    }

    @Test func outOfReachWinsOverOneLiftToGo() throws {
        // A Sunday with nothing yet and two needed; with one needed it still fits.
        #expect(try moment(on: 6, lifts: [-1]) == .outOfReach)
        #expect(try moment(on: 6, lifts: [-1], target: #"{ "floor": 1, "full": 2 }"#) == .nearlyThere)
    }

    @Test func aHardSessionNeedsTwoExercises() {
        #expect(session(monday, exercises: hard).wasHard)
        #expect(!session(monday, exercises: [hard[0]]).wasHard)
        // The same exercise twice is still one.
        #expect(!session(monday, exercises: [hard[0], hard[0]]).wasHard)
    }

    @Test func aLighterOneIsOfferedAndUndone() throws {
        let engine = try TestPlan.engine()
        let before = [session(monday)]
        let one = WeekPick(type: "lighter", sessionsLeft: 1)
        #expect(engine.lighterOne(for: .afterHardSession, pick: nil, history: before) == .offered(one))
        #expect(engine.lighterOne(for: .backAfterBreak, pick: nil, history: before) == .offered(one))
        #expect(engine.lighterOne(for: .afterHardSession, pick: one, history: before) == .picked)
        #expect(engine.lighterOne(for: .newWeek, pick: nil, history: before) == nil)
        // A lighter week already running, at any point in it.
        let running = [session(monday, weekType: "lighter", picked: true)]
        let two = WeekPick(type: "lighter", sessionsLeft: 2)
        #expect(engine.lighterOne(for: .afterHardSession, pick: two, history: running) == nil)
        #expect(engine.lighterOne(for: .afterHardSession, pick: one, history: running) == nil)
    }

    @Test func aPlanWithNoLighterWeekOffersNone() throws {
        let engine = try TestPlan.engine { $0.replacing(#""default_type": "normal""#, with: #""default_type": "lighter""#)
            .replacing(#""weeks": [1, 2], "type": "ease-in" }"#, with: #""weeks": [1, 2], "type": "ease-in" }, { "weeks": 3, "type": "normal" }"#) }
        #expect(engine.lighterOne(for: .afterHardSession, pick: nil, history: []) == nil)
    }
}
