/// A real first, which puts a laurel on Home's cat until Sunday
/// (docs/specs/easter-eggs.md). Each kind comes once, ever.
public struct Laurel: Sendable, Equatable {
    public enum First: Sendable, Equatable, CaseIterable {
        /// A 45 lb plate on each side.
        case plateASide
        /// An assist machine with its help turned off.
        case noHelp
    }

    public let first: First
    public let exercise: String
    /// The day it was done.
    public let day: Day

    public init(first: First, exercise: String, day: Day) {
        self.first = first
        self.exercise = exercise
        self.day = day
    }

    /// The plate everyone counts in, in pounds.
    public static let plate = 45.0
}

extension RulesEngine {
    /// The laurel to wear today: a first from this calendar week, the later one
    /// if there were two. Worked out from the history each time, so deleting the
    /// session takes it back.
    public func laurel(history: [LoggedSession], today: Day) -> Laurel? {
        Laurel.First.allCases
            .compactMap { laurel(for: $0, in: history) }
            .filter { $0.day <= today && $0.day.startOfWeek == today.startOfWeek }
            .max { $0.day < $1.day }
    }

    /// The first time `first` was done, if there was an earlier day short of it.
    /// Someone whose first day with plates was already at 45 a side has been
    /// there before, on a day the log can't know.
    private func laurel(for first: Laurel.First, in history: [LoggedSession]) -> Laurel? {
        var earlierDay: Day?
        for session in history {
            for entry in session.exercises {
                let marks = entry.sets.filter { $0.count > 0 }.compactMap { reached(first, by: $0, in: entry) }
                guard !marks.isEmpty else { continue }
                if marks.contains(true) {
                    guard let earlierDay, earlierDay < session.day else { return nil }
                    return Laurel(first: first, exercise: entry.exercise, day: session.day)
                }
                earlierDay = earlierDay ?? session.day
            }
        }
        return nil
    }

    /// Whether a set reached `first`, or nil when it isn't that kind of set.
    private func reached(_ first: Laurel.First, by set: LoggedSet, in entry: LoggedExercise) -> Bool? {
        let exercise = program.exercise(entry.exercise)
        switch first {
        case .plateASide:
            guard (entry.loadedWith ?? exercise?.defaultLoadedWith) == .plates else { return nil }
            return set.weight >= Laurel.plate - Self.weightTolerance
        case .noHelp:
            guard exercise?.load == .assistance else { return nil }
            return set.weight <= Self.weightTolerance
        }
    }
}
