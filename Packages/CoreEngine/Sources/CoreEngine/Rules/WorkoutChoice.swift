/// One workout of the rotation, to start by hand: out of turn, a second one in a
/// day, or one from an earlier day that wasn't logged then.
public struct WorkoutChoice: Sendable, Equatable {
    public let upNext: UpNext
    /// The last day it was done, up to the day picked. Nil if it hasn't been.
    public let lastDone: Day?
    /// Whether it's the one the rotation asks for on that day.
    public let isNext: Bool
}

extension RulesEngine {
    /// The phase's workouts in the rotation's order, each as it would start on `day`,
    /// which is today or an earlier one.
    public func workoutChoices(on day: Day, _ input: TodayInput) -> [WorkoutChoice] {
        let before = input.history.filter { $0.counts && $0.day <= day }
        let next = nextWorkout(in: input.phase, at: input.gym, history: before, today: day)
        // Today's answer to the restart question moves what's next.
        let isStartingOver = day == input.today && input.restartAnswer == .startOver
        let asked = isStartingOver ? next.restart?.rotationWorkout ?? next.rotationWorkout : next.rotationWorkout
        // A plan may repeat a workout in its rotation; here each is listed once.
        var listed: Set<String> = []
        return input.phase.rotation.filter { listed.insert($0).inserted }.map { entry in
            WorkoutChoice(
                upNext: upNext(entry, on: day, input),
                lastDone: before.last { $0.phase == input.phase.id && $0.rotationWorkout == entry }?.day,
                isNext: entry == asked
            )
        }
    }

    /// `rotationWorkout` as it would start on `day`, whatever the rotation says.
    ///
    /// A picked week, such as a lighter one, is for the sessions from now on, so it
    /// leaves an earlier day alone.
    public func upNext(_ rotationWorkout: String, on day: Day, _ input: TodayInput) -> UpNext {
        let pick = day == input.today ? input.pick : nil
        return UpNext(
            rotationWorkout: rotationWorkout,
            workout: input.gym.workout(for: rotationWorkout),
            week: planWeek(on: day, history: input.history.filter(\.counts), pick: pick),
            pick: pick
        )
    }
}
