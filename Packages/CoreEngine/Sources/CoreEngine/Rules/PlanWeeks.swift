/// A week type picked by hand, such as a lighter week, and how many sessions
/// it has left.
///
/// It lasts one pass through the rotation, because training days follow the
/// rotation, not the calendar. The app keeps the pick, calls `afterSession()`
/// each time it logs a session under it, and drops it when that returns nil or
/// you end it early.
public struct WeekPick: Hashable, Sendable {
    public let type: String
    public let sessionsLeft: Int

    public init(type: String, sessionsLeft: Int) {
        precondition(sessionsLeft > 0, "A picked week needs at least one session left.")
        self.type = type
        self.sessionsLeft = sessionsLeft
    }

    /// A picked week of `type` lasting one pass through `phase`'s rotation.
    public static func start(_ type: String, in phase: Phase) -> WeekPick {
        WeekPick(type: type, sessionsLeft: max(1, phase.rotation.count))
    }

    /// The pick once one more session is logged under it, or nil when that
    /// session was its last.
    public func afterSession() -> WeekPick? {
        sessionsLeft > 1 ? WeekPick(type: type, sessionsLeft: sessionsLeft - 1) : nil
    }
}

/// Which plan week a day falls in, and the week type in force.
public struct PlanWeek: Sendable, Equatable {
    public let number: Int
    public let type: WeekType
    /// True when the type was picked by hand rather than set by the plan.
    public let isPicked: Bool

    public init(number: Int, type: WeekType, isPicked: Bool) {
        self.number = number
        self.type = type
        self.isPicked = isPicked
    }
}

extension RulesEngine {
    /// The plan week `today` falls in. Week 1 is the 7 days starting on the
    /// first logged session's day, and weeks keep counting through breaks and
    /// past the plan's length. With no session yet, it's week 1.
    public func weekNumber(on today: Day, history: [LoggedSession]) -> Int {
        guard let first = history.filter(\.counts).map(\.day).min() else { return 1 }
        let days = first.days(until: today)
        return days < 0 ? 1 : days / 7 + 1
    }

    /// The plan week and its type: a picked week while it lasts, else the
    /// calendar entry covering the week, else the plan's default type.
    public func planWeek(on today: Day, history: [LoggedSession], pick: WeekPick? = nil) -> PlanWeek {
        let number = weekNumber(on: today, history: history)
        if let pick, let picked = program.weekType(pick.type) {
            return PlanWeek(number: number, type: picked, isPicked: true)
        }
        let scheduled = program.weeks.calendar?
            .first { $0.weeks.contains(number) }
            .flatMap { program.weekType($0.type) }
        let type = scheduled ?? program.weekType(program.weeks.defaultType) ?? program.weeks.types[0]
        return PlanWeek(number: number, type: type, isPicked: false)
    }

    /// The week types you may pick by hand: those neither the calendar nor the
    /// default uses, such as a lighter week.
    public var pickableWeekTypes: [WeekType] {
        var scheduled: Set<String> = [program.weeks.defaultType]
        for entry in program.weeks.calendar ?? [] {
            scheduled.insert(entry.type)
        }
        return program.weeks.types.filter { !scheduled.contains($0.id) }
    }
}
