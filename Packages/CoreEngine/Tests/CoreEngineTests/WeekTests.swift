import Testing
@testable import CoreEngine

/// 2026-01-05 is a Monday.
private let monday = day(2026, 1, 5)
private let target = WeeklyTarget(floor: 2, full: 3)

/// Weeks written as letters, oldest first: m missed (1 lift), g good (2), f
/// full (3). The first week starts on `monday`.
private func weeks(_ letters: String, from start: Day = monday) -> [LoggedSession] {
    letters.enumerated().flatMap { index, letter in
        let lifts = ["m": 1, "g": 2, "f": 3][letter] ?? 0
        return (0..<lifts).map { session(start.adding(days: index * 7 + $0 * 2)) }
    }
}

struct WeekTests {
    @Test func weeksStartOnMonday() {
        #expect(monday.weekday == 0)
        #expect(monday.startOfWeek == monday)
        #expect(day(2026, 1, 11).startOfWeek == monday)
        #expect(day(2026, 1, 12).startOfWeek == day(2026, 1, 12))
        // Across a year's end, before 1970, and over a clock change.
        #expect(day(2026, 1, 1).startOfWeek == day(2025, 12, 29))
        #expect(day(1969, 12, 31).startOfWeek == day(1969, 12, 29))
        #expect(day(2026, 3, 8).startOfWeek == day(2026, 3, 2))
        #expect(day(2026, 3, 9).startOfWeek == day(2026, 3, 9))
    }

    @Test func aPlanWithoutATargetGetsOnePassOfItsRotation() throws {
        let program = try TestPlan.program()
        #expect(program.weeklyTarget == nil)
        #expect(program.target(in: try #require(program.phase("three-day"))) == WeeklyTarget(floor: 2, full: 3))
        #expect(program.target(in: try #require(program.phase("two-day"))) == WeeklyTarget(floor: 1, full: 2))

        let long = try TestPlan.program {
            $0.replacing(#"["a", "b", "c"]"#, with: #"["a", "b", "c", "a", "b", "c", "a", "b"]"#)
        }
        #expect(long.target(in: long.phases[0]) == WeeklyTarget(floor: 5, full: 6))
        let single = try TestPlan.program { $0.replacing(#"["a", "b", "c"]"#, with: #"["a"]"#) }
        #expect(single.target(in: single.phases[0]) == WeeklyTarget(floor: 1, full: 1))
    }

    @Test func aPlansOwnTargetWins() throws {
        let program = try TestPlan.program {
            $0.replacing(#""units": "lb","#, with: #""units": "lb", "weekly_target": { "floor": 3, "full": 5 },"#)
        }
        #expect(program.target(in: program.phases[0]) == WeeklyTarget(floor: 3, full: 5))
    }

    @Test func aSundayAndTheMondayAfterAreDifferentWeeks() throws {
        let engine = try TestPlan.engine()
        let history = [session(monday.adding(days: 6)), session(monday.adding(days: 7))]
        let sunday = engine.weekSoFar(history: [history[0]], today: monday.adding(days: 6), target: target)
        #expect(sunday.lifts.count == 1)
        #expect(sunday.daysLeft == 0)
        let next = engine.weekSoFar(history: history, today: monday.adding(days: 7), target: target)
        #expect(next.lifts == [history[1]])
        #expect(next.daysLeft == 6)
    }

    @Test func aWeekCountsLoggedSessionsAndTheDaysLeft() throws {
        let engine = try TestPlan.engine()
        let empty = LoggedSession(day: monday, phase: "three-day", rotationWorkout: "a", weekType: "normal")
        let week = engine.weekSoFar(history: [empty], today: monday, target: target)
        #expect(week.lifts.isEmpty)
        #expect(week.daysLeft == 7)
        #expect(week.toGood == 2 && week.toFull == 3)
        #expect(!week.isGood && !week.isFull)

        let full = engine.weekSoFar(history: weeks("f"), today: monday.adding(days: 5), target: target)
        #expect(full.isGood && full.isFull)
        #expect(full.toGood == 0 && full.toFull == 0)
        #expect(full.daysLeft == 2)
    }
}

struct SteadyWeeksTests {
    /// The run by the spec's words, worked out backwards from the last week, to
    /// check the engine's forward count against.
    private func expected(_ letters: [Character]) -> Int {
        guard let last = letters.last, last != "m" else { return 0 }
        let before = Array(letters.dropLast())
        if before.last == "m", last == "f" {
            return expected(Array(before.dropLast())) + 1
        }
        return expected(before) + 1
    }

    @Test func everyOrderOfUpToFourWeeks() throws {
        let engine = try TestPlan.engine()
        var orders = [""]
        for _ in 1...4 {
            orders = orders.flatMap { order in ["m", "g", "f"].map { order + $0 } }
            for order in orders {
                // Asked on the Monday after, before that week's first lift.
                let today = monday.adding(days: order.count * 7)
                let steady = engine.steadyWeeks(history: weeks(order), today: today, target: target)
                #expect(steady.count == expected(Array(order)), "\(order)")
            }
        }
    }

    @Test(arguments: [
        ("gg", 2), ("ggm", 0), ("ggmf", 3), ("ggmg", 1), ("ggmmf", 1), ("ggmfmf", 4), ("mg", 1),
    ])
    func theSpecsExamples(letters: String, count: Int) throws {
        let engine = try TestPlan.engine()
        let today = monday.adding(days: letters.count * 7)
        #expect(engine.steadyWeeks(history: weeks(letters), today: today, target: target).count == count)
    }

    @Test func thisWeekAddsOnceItsGoodAndNeverBreaksTheRun() throws {
        let engine = try TestPlan.engine()
        let start = monday.adding(days: 14)
        func count(_ lifts: Int, on offset: Int) -> Int {
            let history = weeks("gg") + (0..<lifts).map { session(start.adding(days: $0)) }
            return engine.steadyWeeks(history: history, today: start.adding(days: offset), target: target).count
        }
        #expect(count(0, on: 0) == 2)
        #expect(count(0, on: 6) == 2)
        #expect(count(1, on: 6) == 2)
        #expect(count(2, on: 1) == 3)
        #expect(count(3, on: 2) == 3)
    }

    @Test func aFullWeekIsOfferedAsTheRepairWhileItCanStillHappen() throws {
        let engine = try TestPlan.engine()
        let start = monday.adding(days: 21)
        func steady(_ lifts: Int, on offset: Int, before: String = "ggm") -> SteadyWeeks {
            let history = weeks(before) + (0..<lifts).map { session(start.adding(days: $0)) }
            return engine.steadyWeeks(history: history, today: start.adding(days: offset), target: target)
        }
        #expect(steady(0, on: 0) == SteadyWeeks(count: 0, repairs: 2))
        #expect(steady(0, on: 4) == SteadyWeeks(count: 0, repairs: 2))
        // Three lifts don't fit in Saturday and Sunday.
        #expect(steady(0, on: 5) == SteadyWeeks(count: 0, repairs: nil))
        // Good starts a new run; full brings the old one back.
        #expect(steady(2, on: 2) == SteadyWeeks(count: 1, repairs: 2))
        #expect(steady(3, on: 2) == SteadyWeeks(count: 3, repairs: nil))
        #expect(steady(0, on: 0, before: "gmm") == SteadyWeeks(count: 0, repairs: nil))
    }

    @Test func noHistoryIsNoRun() throws {
        let engine = try TestPlan.engine()
        #expect(engine.steadyWeeks(history: [], today: monday, target: target) == SteadyWeeks(count: 0, repairs: nil))
    }
}

struct GardenTests {
    @Test func aFlowerForEachGoodWeekAndNoneTakenBack() throws {
        let engine = try TestPlan.engine()
        #expect(engine.garden(history: [], target: target).earned.isEmpty)
        #expect(engine.garden(history: weeks("gfm"), target: target).earned == [.week(of: monday, lifts: 2), .week(of: monday.adding(days: 7), lifts: 3)])
    }

    @Test func aComebackIsMoreThanThePlansDaysOff() throws {
        let engine = try TestPlan.engine()
        let first = session(monday)
        let exactly = engine.garden(history: [first, session(monday.adding(days: 7))], target: target)
        #expect(exactly.earned.isEmpty)
        let oneMore = engine.garden(history: [first, session(monday.adding(days: 8))], target: target)
        #expect(oneMore.earned == [.comeback(on: monday.adding(days: 8))])
    }

    @Test func everyTenFlowersBecomeATree() throws {
        let week = Garden.Flower.week(of: monday, lifts: 2), comeback = Garden.Flower.comeback(on: monday)
        let nine = Garden(earned: Array(repeating: week, count: 9))
        #expect(nine.trees == 0 && nine.flowers.count == 9)
        let ten = Garden(earned: Array(repeating: week, count: 10))
        #expect(ten.trees == 1 && ten.flowers.isEmpty)
        let more = Garden(earned: Array(repeating: week, count: 21) + [comeback])
        #expect(more.trees == 2)
        #expect(more.flowers == [week, comeback])
    }
}
