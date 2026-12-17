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
    /// It follows the last session logged in this phase, wrapping around the
    /// rotation, so a missed day never skips a workout. A gym's substitute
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

        let next: String
        if let last = counted.last(where: { $0.phase == phase.id }),
           let index = rotation.firstIndex(of: last.rotationWorkout) {
            next = rotation[(index + 1) % rotation.count]
        } else {
            next = rotation[0]
        }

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
}
