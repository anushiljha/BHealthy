/// What Home's scene is about right now: the table in docs/specs/home.md, in
/// its order. The app gives each its words, its sky and the cat's pose.
public enum HomeMoment: Sendable, Equatable, CaseIterable {
    case sessionOpen
    /// The one moment the engine never answers, since it needs a plan to run.
    case noPlan
    case firstDay
    case firstOneBack
    case weekMade
    case fullWeekMade
    case doneToday
    case backAfterBreak
    case restDay
    case afterHardSession
    case newWeek
    case outOfReach
    case nearlyThere
    case goodWeek
    case fullWeek
    case anyOtherDay

    /// Whether a session was finished today.
    public var isDoneToday: Bool {
        switch self {
        case .firstOneBack, .weekMade, .fullWeekMade, .doneToday: true
        default: false
        }
    }
}

/// "Make it a lighter one", under Start.
public enum LighterOne: Sendable, Equatable {
    /// Tapping picks this week type, for one session.
    case offered(WeekPick)
    /// Picked already; tapping again undoes it.
    case picked
}

extension RulesEngine {
    /// The first moment that fits, from the same inputs as Today's card.
    public func homeMoment(_ input: TodayInput) -> HomeMoment {
        let today = input.today
        let counted = input.history.filter(\.counts)
        if input.openSession != nil { return .sessionOpen }
        guard let last = counted.last else { return .firstDay }

        let week = weekSoFar(history: counted, today: today, target: program.target(in: input.phase))
        if last.day == today {
            if let before = counted.last(where: { $0.day < today }), isBreak(from: before.day, to: today) {
                return .firstOneBack
            }
            if week.lifts.count == week.target.floor { return .weekMade }
            if week.lifts.count == week.target.full { return .fullWeekMade }
            return .doneToday
        }

        if isBreak(from: last.day, to: today) { return .backAfterBreak }
        if last.day.days(until: today) == 1 { return .restDay }
        if last.wasHard { return .afterHardSession }
        if today.weekday == 0, week.lifts.isEmpty { return .newWeek }
        if week.toGood > week.daysLeft { return .outOfReach }
        if week.toGood == 1 { return .nearlyThere }
        if week.isFull { return .fullWeek }
        if week.isGood { return .goodWeek }
        return .anyOtherDay
    }

    /// Whether to show "Make it a lighter one": after a hard session or a
    /// break, unless the plan has no lighter week or one is already running.
    public func lighterOne(for moment: HomeMoment, pick: WeekPick?, history: [LoggedSession]) -> LighterOne? {
        guard moment == .afterHardSession || moment == .backAfterBreak,
              let lighter = pickableWeekTypes.first
        else { return nil }
        guard let pick else {
            return .offered(WeekPick(type: lighter.id, sessionsLeft: 1))
        }
        // The last session of a longer pick also has one left, but the session
        // before it was a picked one too.
        let isRunning = history.last(where: \.counts)?.pickedWeek ?? false
        return pick.sessionsLeft == 1 && !isRunning ? .picked : nil
    }
}

extension LoggedSession {
    /// Failed sets on two or more exercises.
    public var wasHard: Bool {
        let failed = exercises.filter { entry in
            entry.sets.contains { entry.target.isFailed($0.count) }
        }
        return Set(failed.map(\.exercise)).count >= 2
    }
}
