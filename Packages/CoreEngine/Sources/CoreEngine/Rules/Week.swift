/// The calendar weeks Home counts, Monday to Sunday (docs/specs/home.md). The
/// plan's own weeks, which set sets and effort, are in PlanWeeks.swift.

extension Day {
    /// 0 for Monday through 6 for Sunday.
    public var weekday: Int {
        // Day 0, January 1, 1970, was a Thursday.
        let shifted = (ordinal + 3) % 7
        return shifted < 0 ? shifted + 7 : shifted
    }

    /// The Monday of this day's week.
    public var startOfWeek: Day {
        adding(days: -weekday)
    }
}

/// How many lifts make a week: `floor` for a good one, `full` for a full one.
public struct WeeklyTarget: Decodable, Sendable, Equatable {
    public let floor: Int
    public let full: Int

    public init(floor: Int, full: Int) {
        precondition(floor >= 1 && floor <= full, "A week's floor runs from 1 to its full mark.")
        self.floor = floor
        self.full = full
    }

    /// The most lifts a week can ask for.
    public static let highest = 6

    /// For a plan that doesn't say: one pass through the rotation makes a full
    /// week, and one fewer a good one.
    public static func standard(for phase: Phase) -> WeeklyTarget {
        let full = min(highest, max(1, phase.rotation.count))
        return WeeklyTarget(floor: max(1, full - 1), full: full)
    }
}

extension Program {
    /// The plan's weekly target, or the standard one for `phase`.
    public func target(in phase: Phase) -> WeeklyTarget {
        weeklyTarget ?? .standard(for: phase)
    }
}

/// This week's lifts against the target.
public struct WeekSoFar: Sendable, Equatable {
    /// The week's sessions, oldest first.
    public let lifts: [LoggedSession]
    /// Days a lift could still land on: today, unless it has one, to Sunday.
    public let daysLeft: Int
    public let target: WeeklyTarget

    public var isGood: Bool { lifts.count >= target.floor }
    public var isFull: Bool { lifts.count >= target.full }
    /// Lifts still to do for a good week, 0 once it is one.
    public var toGood: Int { max(0, target.floor - lifts.count) }
    /// Lifts still to do for a full week, 0 once it is one.
    public var toFull: Int { max(0, target.full - lifts.count) }
}

/// Good weeks in a row, and a run that a full week would restore.
public struct SteadyWeeks: Sendable, Equatable {
    /// Ends last week, or this week once it's good. 0 after a missed week.
    public let count: Int
    /// The run last week's miss interrupted, while a full week can still bring
    /// it back: "A full week brings back your 6".
    public let repairs: Int?

    /// Counts and repairs below this aren't worth showing.
    public static let shownFrom = 2

    public init(count: Int, repairs: Int?) {
        self.count = count
        self.repairs = repairs
    }
}

/// Everything earned, in the order it was. Worked out from the history each
/// time, so there is nothing to store or repair.
public struct Garden: Sendable, Equatable {
    /// Each remembers what earned it, so it can say so when it's asked.
    public enum Flower: Sendable, Equatable {
        /// A good week, by its Monday, and the lifts it held in the end.
        case week(of: Day, lifts: Int)
        /// The first session after a break: a gold one.
        case comeback(on: Day)

        public var isGold: Bool {
            if case .comeback = self { true } else { false }
        }
    }

    public let earned: [Flower]

    public init(earned: [Flower]) {
        self.earned = earned
    }

    /// Every ten flowers become a tree on the hills.
    public static let flowersPerTree = 10

    public var trees: Int { earned.count / Self.flowersPerTree }
    /// The flowers since the last tree, nine at most.
    public var flowers: [Flower] { Array(earned.suffix(earned.count % Self.flowersPerTree)) }
}

extension RulesEngine {
    /// The lifts from Monday to `today`, and the days left.
    public func weekSoFar(history: [LoggedSession], today: Day, target: WeeklyTarget) -> WeekSoFar {
        let monday = today.startOfWeek
        let lifts = history.filter { $0.counts && $0.day.startOfWeek == monday }
        let liftedToday = lifts.contains { $0.day == today }
        return WeekSoFar(lifts: lifts, daysLeft: 7 - today.weekday - (liftedToday ? 1 : 0), target: target)
    }

    /// The run of good weeks. One missed week hides it, and a full week
    /// straight after brings it back; the missed week isn't counted. Two missed
    /// weeks in a row, or a merely good week after a miss, start again.
    public func steadyWeeks(history: [LoggedSession], today: Day, target: WeeklyTarget) -> SteadyWeeks {
        var liftsIn: [Int: Int] = [:]
        for session in history where session.counts {
            liftsIn[session.day.startOfWeek.ordinal, default: 0] += 1
        }
        let thisMonday = today.startOfWeek.ordinal
        guard let first = liftsIn.keys.min(), first <= thisMonday else {
            return SteadyWeeks(count: 0, repairs: nil)
        }

        var run = 0
        // The run a single missed week interrupted, for the week after it.
        var interrupted: Int?
        for monday in stride(from: first, to: thisMonday, by: 7) {
            let lifts = liftsIn[monday, default: 0]
            if lifts < target.floor {
                interrupted = run > 0 ? run : nil
                run = 0
            } else {
                run = Self.run(run, after: interrupted, isFull: lifts >= target.full)
                interrupted = nil
            }
        }

        // This week isn't over, so it can add to the run but not miss.
        let week = weekSoFar(history: history, today: today, target: target)
        if week.isGood {
            run = Self.run(run, after: interrupted, isFull: week.isFull)
        }
        let canRepair = !week.isFull && week.toFull <= week.daysLeft
        return SteadyWeeks(count: run, repairs: canRepair ? interrupted : nil)
    }

    /// The run once a good week is added to it.
    private static func run(_ run: Int, after interrupted: Int?, isFull: Bool) -> Int {
        if let interrupted, isFull {
            return interrupted + 1
        }
        return run + 1
    }

    /// A flower for each good week, on the lift that made it, and a gold one
    /// for each first session after a break.
    public func garden(history: [LoggedSession], target: WeeklyTarget) -> Garden {
        var earned: [Garden.Flower] = []
        var liftsIn: [Day: Int] = [:]
        /// Where each good week's flower is, for the lifts still to come in it.
        var planted: [Day: Int] = [:]
        var lastDay: Day?
        for session in history where session.counts {
            if let lastDay, isBreak(from: lastDay, to: session.day) {
                earned.append(.comeback(on: session.day))
            }
            lastDay = session.day
            let monday = session.day.startOfWeek
            let lifts = liftsIn[monday, default: 0] + 1
            liftsIn[monday] = lifts
            if let index = planted[monday] {
                earned[index] = .week(of: monday, lifts: lifts)
            } else if lifts >= target.floor {
                planted[monday] = earned.count
                earned.append(.week(of: monday, lifts: lifts))
            }
        }
        return Garden(earned: earned)
    }

    /// Whether more days than the plan's `restart_after_days_off` passed.
    func isBreak(from last: Day, to day: Day) -> Bool {
        last.days(until: day) > program.restartDays
    }
}
