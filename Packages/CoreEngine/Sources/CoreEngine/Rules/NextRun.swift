/// How a run felt, which decides the next one.
public enum RunFeel: String, Sendable, CaseIterable {
    case manageable, hard, hurt
}

/// A finished run. The stage's rounds and seconds are copied in, so a later plan never
/// rewrites what happened.
public struct LoggedRun: Sendable, Equatable {
    public var day: Day
    public var stage: RunStage
    public var joggedSeconds: Int
    /// Nil until you say.
    public var feel: RunFeel?

    public init(day: Day, stage: RunStage, joggedSeconds: Int, feel: RunFeel? = nil) {
        self.day = day
        self.stage = stage
        self.joggedSeconds = joggedSeconds
        self.feel = feel
    }

    /// Whether all its jogging was done.
    public var isWhole: Bool { joggedSeconds >= stage.jogging }
}

/// What to run next.
public struct NextRun: Sendable, Equatable {
    /// A reason to wait a day. It's only ever said, never enforced.
    public enum Caution: Sendable, Equatable {
        case ranToday, ranYesterday
        /// The last run hurt, and the days off after it aren't over.
        case stillHealing
    }

    /// The stage's place in the plan, from 0.
    public let index: Int
    public let stage: RunStage
    /// Which run at the stage it is, from 1. It passes `runsPerStage` when a stage
    /// is repeated.
    public let number: Int
    public let caution: Caution?
}

extension WalkRun {
    /// Whole days without running after a run that hurt.
    public static let restDaysAfterPain = 2

    /// The run to suggest on `day` after `history`, oldest first.
    public func nextRun(after history: [LoggedRun], on day: Day) -> NextRun {
        let index = nextStage(after: history)
        return run(at: index, after: history, on: day)
    }

    /// The run at a stage picked by hand.
    public func run(at index: Int, after history: [LoggedRun], on day: Day) -> NextRun {
        let index = min(max(0, index), stages.count - 1)
        let stage = stages[index]
        return NextRun(
            index: index, stage: stage, number: wholeRuns(at: stage, in: history) + 1,
            caution: caution(after: history, on: day)
        )
    }

    private func nextStage(after history: [LoggedRun]) -> Int {
        guard let last = history.last else { return 0 }
        let index = place(of: last.stage)
        switch last.feel {
        case .hurt:
            return max(0, index - 1)
        case .manageable where last.isWhole && wholeRuns(at: stages[index], in: history) >= runsPerStage:
            return min(index + 1, stages.count - 1)
        default:
            return index
        }
    }

    /// The whole runs at `stage` since the last one that hurt.
    private func wholeRuns(at stage: RunStage, in history: [LoggedRun]) -> Int {
        let start = history.lastIndex { $0.feel == .hurt }.map { $0 + 1 } ?? 0
        return history[start...].count { $0.stage.id == stage.id && $0.isWhole }
    }

    /// Where a logged stage is in this plan. One the plan no longer has falls back to
    /// the last stage that asks for no more jogging than it did.
    private func place(of logged: RunStage) -> Int {
        stages.firstIndex { $0.id == logged.id }
            ?? stages.lastIndex { $0.jogging <= logged.jogging }
            ?? 0
    }

    private func caution(after history: [LoggedRun], on day: Day) -> NextRun.Caution? {
        // One logged for a later day says nothing about today.
        guard let last = history.last(where: { $0.day <= day }) else { return nil }
        let days = last.day.days(until: day)
        if last.feel == .hurt, days <= Self.restDaysAfterPain { return .stillHealing }
        switch days {
        case 0: return .ranToday
        case 1: return .ranYesterday
        default: return nil
        }
    }
}
