/// A lift that has climbed, for Home's Going up section.
public struct Climb: Sendable, Equatable {
    public struct Point: Sendable, Equatable {
        public let day: Day
        /// The working weight that day.
        public let weight: Double

        public init(day: Day, weight: Double) {
            self.day = day
            self.weight = weight
        }
    }

    public let exercise: String
    /// The target it was last done at, which its history opens at.
    public let target: Target
    /// The window's ordinary sessions at that target, oldest first.
    public let points: [Point]

    public init(exercise: String, target: Target, points: [Point]) {
        precondition(points.count > 1, "A climb needs somewhere to start and somewhere to be.")
        self.exercise = exercise
        self.target = target
        self.points = points
    }

    /// Negative on an assist machine, where less help is the climb.
    public var change: Double { points[points.count - 1].weight - points[0].weight }
    public var since: Day { points[0].day }
}

/// A lift that has stopped moving, for Home's nudge.
public struct Stall: Sendable, Equatable {
    public let exercise: String
    /// The working weight it has stayed at.
    public let weight: Double
    public let target: Target
    /// Sessions in a row at this weight without a gain, 2 or more.
    public let sessions: Int
    /// The weight the plan's deload drops to next time, if one is due. One more
    /// rep would be the wrong advice then.
    public let easesTo: Double?
}

/// A lift that adds a step in the next workout, and the weight it reaches.
public struct NextRise: Sendable, Equatable {
    public let exercise: String
    public let weight: Double
}

extension RulesEngine {
    /// How far back Home looks for climbs and stalls: 8 weeks.
    public static let liftWindowDays = 56

    /// The lifts that climbed the most steps in the window, at most `limit`.
    /// Counting steps, not pounds, keeps a leg press from always outranking a
    /// curl. A tie goes to the lift done last.
    public func climbs(
        history: [LoggedSession], today: Day, steps: [String: Double] = [:], limit: Int = 2
    ) -> [Climb] {
        let ranked = recentLifts(history: history, today: today).compactMap { lift -> (Climb, Double, Int)? in
            guard lift.entries.count > 1 else { return nil }
            let climb = Climb(exercise: lift.exercise.id, target: lift.target, points: lift.entries.map {
                Climb.Point(day: $0.day, weight: Weights.working($0.entry.sets))
            })
            let gain = lift.exercise.load == .assistance ? -climb.change : climb.change
            guard gain > Self.weightTolerance else { return nil }
            return (climb, gain / (steps[lift.exercise.id] ?? lift.exercise.defaultStep), lift.lastDone)
        }
        return ranked
            .sorted { abs($0.1 - $1.1) > 1e-9 ? $0.1 > $1.1 : $0.2 > $1.2 }
            .prefix(limit)
            .map(\.0)
    }

    /// The lift stalled the longest: the same working weight and no more reps
    /// in total, session after session, and not due to go up. A tie goes to
    /// the lift done last. Only lifts done in the window count, so one the plan
    /// dropped long ago isn't brought up.
    public func stall(history: [LoggedSession], today: Day, steps: [String: Double] = [:]) -> Stall? {
        let week = PlanWeek(number: 1, type: program.weeks.types[0], isPicked: false)
        var best: (stall: Stall, lastDone: Int)?
        for lift in recentLifts(history: history, today: today) {
            guard let last = lift.entries.last?.entry else { continue }
            let weight = Weights.working(last.sets)
            var sessions = 1
            for (later, earlier) in zip(lift.entries.reversed(), lift.entries.reversed().dropFirst()) {
                guard abs(Weights.working(earlier.entry.sets) - weight) <= Self.weightTolerance,
                      later.entry.totalCount <= earlier.entry.totalCount
                else { break }
                sessions += 1
            }
            guard sessions > 1 else { continue }

            let next = suggestion(
                for: lift.exercise, target: last.target, week: week,
                step: steps[lift.exercise.id] ?? lift.exercise.defaultStep,
                loadedWith: last.loadedWith, history: history
            )
            guard next.reason != .addStep, next.reason != .topReached else { continue }
            let stall = Stall(
                exercise: lift.exercise.id, weight: weight, target: last.target, sessions: sessions,
                easesTo: next.reason == .deload ? next.weight : nil
            )
            if let best, (best.stall.sessions, best.lastDone) > (sessions, lift.lastDone) { continue }
            best = (stall, lift.lastDone)
        }
        return best?.stall
    }

    /// The first lift in `workout` that adds a step today, for Home's news:
    /// "Leg press goes up to 227.5 lb today". `loads` holds the lifts you
    /// switched between plates and a pin at today's gym.
    public func nextRise(
        in workout: Workout, week: PlanWeek, history: [LoggedSession],
        steps: [String: Double] = [:], loads: [String: Exercise.LoadedWith] = [:]
    ) -> NextRise? {
        for slot in workout.blocks.flatMap(\.slots) {
            guard let exercise = program.exercise(slot.exercise) else { continue }
            let next = suggestion(
                for: exercise, target: slot.target, week: week,
                step: steps[exercise.id] ?? exercise.defaultStep,
                loadedWith: loads[exercise.id], history: history
            )
            if next.reason == .addStep, let weight = next.weight {
                return NextRise(exercise: exercise.id, weight: weight)
            }
        }
        return nil
    }

    private struct RecentLift {
        let exercise: Exercise
        /// The one it was last done at.
        let target: Target
        let entries: [(day: Day, entry: LoggedExercise)]
        /// The last session's place in the history, which breaks ties.
        let lastDone: Int
    }

    /// Each exercise the plan still has, with its ordinary sessions in the
    /// window at the target it was last done at, counted the way it was then.
    private func recentLifts(history: [LoggedSession], today: Day) -> [RecentLift] {
        var entries: [String: [(order: Int, day: Day, entry: LoggedExercise)]] = [:]
        for (order, session) in history.enumerated()
        where !session.pickedWeek && session.day.days(until: today) < Self.liftWindowDays {
            for entry in session.exercises where !entry.sets.isEmpty {
                entries[entry.exercise, default: []].append((order, session.day, entry))
            }
        }
        // In the plan's order, so the answer never depends on a dictionary's.
        return program.exercises.compactMap { exercise in
            guard let done = entries[exercise.id], let last = done.last else { return nil }
            let loadedWith = last.entry.loadedWith ?? exercise.defaultLoadedWith
            return RecentLift(
                exercise: exercise,
                target: last.entry.target,
                entries: done
                    .filter { $0.entry.target == last.entry.target && exercise.counts($0.entry, as: loadedWith) }
                    .map { ($0.day, $0.entry) },
                lastDone: last.order
            )
        }
    }
}

extension LoggedExercise {
    /// Reps over every set, or seconds, meters or steps.
    var totalCount: Int {
        sets.reduce(0) { $0 + $1.count }
    }
}
