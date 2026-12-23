/// The workout that comes next, and the question to ask first after a break.
public struct NextWorkout: Sendable, Equatable {
    /// The rotation entry that's up, such as "b".
    public let rotationWorkout: String
    /// The workout to do at today's gym: the entry itself, or the gym's
    /// substitute for it.
    public let workout: String
    /// Set when it's been long enough to ask whether to restart the rotation.
    public let restart: RestartQuestion?
}

/// "It's been a while: carry on, or restart at the first workout?"
public struct RestartQuestion: Sendable, Equatable {
    public let daysSinceLastSession: Int
    /// The rotation entry a restart would begin with.
    public let rotationWorkout: String
    /// The workout a restart would mean at today's gym.
    public let workout: String
}

extension RulesEngine {
    /// The next workout in `phase` at `gym`.
    ///
    /// It's the one you've gone longest without, so a workout done out of turn
    /// never drops the one it jumped over, and a missed day never skips one. Done in
    /// order, that's the rotation, wrapping around. A gym's substitute
    /// counts as the entry it replaced. When more than the plan's restart days
    /// have passed since the last session in any phase, the answer carries the
    /// restart question, unless the next workout is the first one anyway.
    public func nextWorkout(
        in phase: Phase,
        at gym: Gym,
        history: [LoggedSession],
        today: Day
    ) -> NextWorkout {
        precondition(!phase.rotation.isEmpty, "A phase's rotation can't be empty.")
        let rotation = phase.rotation
        let counted = history.filter(\.counts)

        let next = longestWithout(in: phase, history: counted)

        var restart: RestartQuestion?
        if let lastDay = counted.map(\.day).max(), next != rotation[0] {
            let gap = lastDay.days(until: today)
            if gap > program.restartDays {
                restart = RestartQuestion(
                    daysSinceLastSession: gap,
                    rotationWorkout: rotation[0],
                    workout: gym.workout(for: rotation[0])
                )
            }
        }

        return NextWorkout(rotationWorkout: next, workout: gym.workout(for: next), restart: restart)
    }

    /// The entry of `phase`'s rotation done longest ago. Ones not done at all come
    /// first, in the rotation's order after the last one done.
    ///
    /// Only the sessions since the last long break count. After one you may have
    /// started over at the first workout, and what came before mustn't pull you back.
    private func longestWithout(in phase: Phase, history: [LoggedSession]) -> String {
        let rotation = phase.rotation
        var done: [String] = []
        var lastDay: Day?
        var isAfterBreak = false
        for session in history {
            if let lastDay, lastDay.days(until: session.day) > program.restartDays { isAfterBreak = true }
            lastDay = session.day
            guard session.phase == phase.id, rotation.contains(session.rotationWorkout) else { continue }
            if isAfterBreak { done = [] }
            isAfterBreak = false
            done.append(session.rotationWorkout)
        }

        guard let last = done.last.flatMap({ rotation.firstIndex(of: $0) }) else { return rotation[0] }
        return rotation.indices
            .map { turn in
                let entry = rotation[(last + 1 + turn) % rotation.count]
                return (entry: entry, turn: turn, doneAt: done.lastIndex(of: entry) ?? -1)
            }
            .min { ($0.doneAt, $0.turn) < ($1.doneAt, $1.turn) }?
            .entry ?? rotation[0]
    }
}
