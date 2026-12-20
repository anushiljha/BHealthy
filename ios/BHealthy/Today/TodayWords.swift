import CoreEngine
import Foundation

/// Today's words, worked out from the engine's card and the plan. Kept apart
/// from the views so the card and the design gallery say the same things.
struct TodayWords {
    let program: Program
    let today: Day

    // MARK: Names

    func workoutName(_ id: String) -> String {
        program.workout(id)?.name ?? id
    }

    func exerciseName(_ id: String) -> String {
        program.exercise(id)?.name ?? id
    }

    /// The letter on a workout's medallion: the rotation entry's, so a gym's
    /// substitute still shows the letter it stands in for.
    func letter(_ rotationWorkout: String) -> String {
        program.workout(rotationWorkout)?.letter ?? "?"
    }

    // MARK: The mascot's note

    /// Two lines beside the mascot: what happened last, and what's next.
    func note(for card: TodayCard, lastSession: LoggedSession?) -> (String, String) {
        let lastLift = lastSession.map { "Last lift: \(workoutName($0.workout)), \($0.day.spoken(from: today))." }
        switch card {
        case .ready(let next):
            guard let lastLift else {
                return ("Nothing logged yet.", "\(workoutName(next.workout)) is up first.")
            }
            return (lastLift, "\(workoutName(next.workout)) is up next.")
        case .restart(let question, _):
            return ("Hey, welcome back.", lastLift ?? "It's been \(question.daysSinceLastSession) days.")
        case .doneToday(let done):
            return ("\(workoutName(done.session.workout)), done. Nice.",
                    "\(workoutName(done.next.workout)) is next, whenever you're ready.")
        case .sessionOpen(let session, _):
            return ("\(workoutName(session.workout)) is still going.", "Pick it up where you left off.")
        }
    }

    // MARK: The card

    /// The capitals at the card's top left.
    func tag(for card: TodayCard) -> String {
        switch card {
        case .ready(let next):
            if let pick = next.pick {
                return "\(next.week.type.name) · \(pick.sessionsLeft) left"
            }
            return "Next up"
        case .restart: return "After a break"
        case .doneToday: return "Done today"
        case .sessionOpen: return "Still going"
        }
    }

    /// "Week 3", with the week type when it isn't the plan's default and the
    /// tag doesn't already say it.
    func weekLabel(for card: TodayCard) -> String {
        let week: PlanWeek
        var tagNamesType = false
        switch card {
        case .ready(let next):
            week = next.week
            tagNamesType = next.pick != nil
        case .restart(_, let carryOn): week = carryOn.week
        case .doneToday(let done): week = done.week
        case .sessionOpen(_, let openWeek): week = openWeek
        }
        guard week.type.id != program.weeks.defaultType, !tagNamesType else {
            return "Week \(week.number)"
        }
        return "Week \(week.number) · \(week.type.name)"
    }

    /// The line under a workout's name: its shape and minutes, or what stands
    /// in for what, or what a picked week changes.
    func upNextLine(_ next: UpNext) -> String {
        if next.pick != nil {
            let lighter = "about \(RulesEngine.lighterWeekPercent)% lighter"
            guard let maxSets = next.week.type.maxSets else { return lighter.capitalizedFirst }
            return "\(counted(maxSets, "set", "sets")) each, \(lighter)"
        }
        guard let workout = program.workout(next.workout) else { return "" }
        let minutes = workout.minutes.map { " · about \($0) min" } ?? ""
        if next.workout != next.rotationWorkout {
            return "Stands in for \(workoutName(next.rotationWorkout))\(minutes)"
        }
        return shape(workout) + minutes
    }

    /// "3 supersets and 1 exercise".
    func shape(_ workout: Workout) -> String {
        let supersets = workout.supersetCount
        let singles = workout.singleCount
        switch (supersets, singles) {
        case (0, _): return counted(singles, "exercise", "exercises")
        case (_, 0): return counted(supersets, "superset", "supersets")
        default:
            return "\(counted(supersets, "superset", "supersets")) and \(counted(singles, "exercise", "exercises"))"
        }
    }

    /// "52 min · 26 sets · 1 failed set".
    func doneLine(_ done: DoneToday, minutes: Int?) -> String {
        var parts: [String] = []
        if let minutes { parts.append("\(minutes) min") }
        parts.append(counted(done.session.loggedSetCount, "set", "sets"))
        let failed = done.session.failedSetCount
        if failed > 0 { parts.append(counted(failed, "failed set", "failed sets")) }
        return parts.joined(separator: " · ")
    }

    /// "Last backup 9 days ago", or "No backup yet"; the card adds Back up now.
    func backupLine(_ reminder: BackupReminder) -> String {
        switch reminder {
        case .lastBackup(let days): "Last backup \(days) days ago"
        case .never: "No backup yet"
        }
    }

    /// "Workout A · 5 of 14 sets logged" is split: the name is the title.
    func openLine(_ session: LoggedSession) -> String {
        "\(session.loggedSetCount) of \(counted(session.plannedSetCount, "set", "sets")) logged"
    }

    /// "+2.5 lb", or on an assist machine "5 lb less help".
    func change(_ step: StepUp) -> String {
        step.change < 0 ? "\(pounds(-step.change)) lb less help" : "+\(pounds(step.change)) lb"
    }

    func restartText(_ question: RestartQuestion, carryOn: UpNext) -> String {
        "It's been \(question.daysSinceLastSession) days. The rotation can start over at "
            + "\(workoutName(question.workout)), or carry on with \(workoutName(carryOn.workout)), which was next."
    }

    /// "Take a lighter week" or "End the lighter week".
    func pickToggle(_ type: WeekType, isOn: Bool) -> String {
        let name = type.name.lowercased()
        return isOn ? "End the \(name)" : "Take a \(name)"
    }
}

private extension String {
    var capitalizedFirst: String {
        prefix(1).uppercased() + dropFirst()
    }
}
