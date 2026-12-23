import CoreEngine
import Foundation

/// Today's words, worked out from the engine's card and the plan. Kept apart
/// from the views so the screen, Home, the debug page and VoiceOver say the same
/// things.
struct TodayWords {
    let program: Program
    let today: Day

    /// The live session's words, for what a lift asks for and what's logged.
    private var session: SessionWords { SessionWords(program: program) }

    // MARK: Names

    func workoutName(_ id: String) -> String {
        program.workout(id)?.name ?? id
    }

    /// The name on a button, which has room for what comes before a colon: "Backup"
    /// for "Backup: dumbbells and a bench".
    func shortName(_ id: String) -> String {
        let name = workoutName(id)
        return name.split(separator: ":").first.map(String.init) ?? name
    }

    func exerciseName(_ id: String) -> String {
        program.exercise(id)?.name ?? id
    }

    /// The letter on a workout's medallion: the rotation entry's, so a gym's
    /// substitute still shows the letter it stands in for.
    func letter(_ rotationWorkout: String) -> String {
        program.workout(rotationWorkout)?.letter ?? "?"
    }

    // MARK: The scene

    /// "Wed, Dec 23".
    static func date(_ day: Day) -> String {
        day.date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
    }

    /// "Wed, Dec 23, week 3", with the week type after it when it isn't the plan's
    /// default and the line under the workout doesn't already say it.
    func dateLine(for card: TodayCard) -> String {
        let week: PlanWeek
        var day = today
        var isPicked = false
        switch card {
        case .ready(let next):
            week = next.week
            isPicked = next.pick != nil
        case .restart(_, let carryOn): week = carryOn.week
        case .doneToday(let done): week = done.week
        case .sessionOpen(let session, let openWeek):
            week = openWeek
            // One being added for an earlier day shows that day.
            day = session.day
        }
        let line = "\(Self.date(day)), week \(week.number)"
        guard week.type.id != program.weeks.defaultType, !isPicked else { return line }
        return "\(line), \(week.type.name.lowercased())"
    }

    func headline(for card: TodayCard) -> String {
        switch card {
        case .ready(let next): workoutName(next.workout)
        case .restart: "Restart the rotation?"
        case .doneToday(let done): "\(workoutName(done.session.workout)), done"
        case .sessionOpen(let session, _): workoutName(session.workout)
        }
    }

    /// Beside the gym's name: what a picked week leaves, what the workout stands in
    /// for, or its minutes.
    func aside(_ next: UpNext) -> String? {
        if let pick = next.pick {
            let name = next.week.type.name
            guard pick.sessionsLeft == 1 else { return "\(name), \(pick.sessionsLeft) left" }
            // One lighter workout isn't a week.
            return name.hasSuffix(" week") ? "\(name.dropLast(5)) workout" : name
        }
        if next.workout != next.rotationWorkout {
            return "Stands in for \(workoutName(next.rotationWorkout))"
        }
        return program.workout(next.workout)?.minutes.map { "\($0) min" }
    }

    /// The line under the headline, in every state but ready, where the gym is.
    func line(for card: TodayCard, minutes: Int?) -> String? {
        switch card {
        case .ready: nil
        case .restart(let question, _): "It's been \(question.daysSinceLastSession) days."
        case .doneToday(let done): doneLine(done, minutes: minutes)
        case .sessionOpen(let session, _): setsDone(session)
        }
    }

    /// "9 of 26 sets done".
    private func setsDone(_ session: LoggedSession) -> String {
        "\(session.loggedSetCount) of \(counted(session.plannedSetCount, "set", "sets")) done"
    }

    /// "52 min, 26 sets, 1 below target".
    private func doneLine(_ done: DoneToday, minutes: Int?) -> String {
        let failed = done.session.failedSetCount
        return [
            minutes.map { "\($0) min" },
            counted(done.session.loggedSetCount, "set", "sets"),
            failed > 0 ? "\(failed) below target" : nil,
        ]
        .compactMap { $0 }
        .joined(separator: ", ")
    }

    /// The scene read aloud: "Workout A at Main gym, about 50 minutes, 9 lifts", or
    /// "Workout A, 9 of 26 sets done".
    func sceneSentence(_ model: TodayModel) -> String {
        guard let card = model.card else { return "" }
        let headline = headline(for: card)
        let sentence: String
        switch card {
        case .ready(let next):
            sentence = [
                model.gym.map { "\(headline) at \($0.name)" } ?? headline,
                next.pick != nil || next.workout != next.rotationWorkout ? aside(next) : nil,
                program.workout(next.workout)?.minutes.map { "about \(counted($0, "minute", "minutes"))" },
                counted(model.lifts.count, "lift", "lifts"),
            ]
            .compactMap { $0 }
            .joined(separator: ", ")
        case .restart:
            sentence = [headline, line(for: card, minutes: nil)].compactMap { $0 }.joined(separator: " ")
        case .doneToday, .sessionOpen:
            sentence = [headline, line(for: card, minutes: model.minutesToday)].compactMap { $0 }.joined(separator: ", ")
        }
        return "\(dateLine(for: card)). \(sentence)"
    }

    // MARK: The button

    /// "The warm-up first, 4 moves", or the first lift when there's no warm-up.
    func startDetail(_ next: UpNext, first: TodayModel.Lift?) -> String? {
        if let warmup = program.workout(next.workout)?.warmup.flatMap({ program.warmup($0) }), !warmup.items.isEmpty {
            return "The warm-up first, \(counted(warmup.items.count, "move", "moves"))"
        }
        return first.map { "\($0.exercise.name) first" }
    }

    /// Under a workout you can pick: "Next, last done Monday", "Not done yet". For an
    /// earlier day it's as things stood then: "Not done by then".
    func choiceDetail(_ choice: WorkoutChoice, on day: Day) -> String {
        let last = choice.lastDone.map { "last done \($0.spoken(from: today))" }
            ?? (day < today ? "not done by then" : "not done yet")
        return choice.isNext ? "Next, \(last)" : last.prefix(1).uppercased() + last.dropFirst()
    }

    /// "Dumbbell bench press is next".
    func resumeDetail(_ next: TodayModel.Lift?) -> String {
        next.map { "\($0.exercise.name) is next" } ?? "Every lift is over"
    }

    /// "Take a lighter week" or "End the lighter week".
    func pickToggle(_ type: WeekType, isOn: Bool) -> String {
        let name = type.name.lowercased()
        return isOn ? "End the \(name)" : "Take a \(name)"
    }

    /// "Last backup 9 days ago", or "No backup yet"; the sheet adds Back up now.
    func backupLine(_ reminder: BackupReminder) -> String {
        switch reminder {
        case .lastBackup(let days): "Last backup \(days) days ago"
        case .never: "No backup yet"
        }
    }

    /// "9 of 26 sets logged", on Home's button.
    func openLine(_ session: LoggedSession) -> String {
        "\(session.loggedSetCount) of \(counted(session.plannedSetCount, "set", "sets")) logged"
    }

    // MARK: A lift's row

    /// "3 × 6–8", "2 × 8 each side".
    func plan(_ lift: TodayModel.Lift) -> String {
        session.plan(sets: lift.sets, target: lift.target) + (lift.exercise.perSide == true ? " each side" : "")
    }

    /// "95 × 8, 95 × 7, 95 × 6".
    func logged(_ lift: TodayModel.Lift) -> String {
        session.logged(lift.logged, load: lift.exercise.load, kind: lift.target.kind)
    }

    func setsLeft(_ count: Int) -> String { session.setsLeft(count) }

    /// "95 lb", "find a weight" for a lift never done, or nil when there's no weight
    /// to load.
    func weight(_ lift: TodayModel.Lift) -> String? {
        let isBodyweight = lift.exercise.load == .bodyweight
        guard let weight = lift.load.weight else { return isBodyweight ? nil : "find a weight" }
        return isBodyweight && weight == 0 ? nil : "\(pounds(weight)) lb"
    }

    /// "+5 lb", or on an assist machine "5 lb less help".
    func change(_ lift: TodayModel.Lift) -> String? {
        lift.load.change.map { $0 < 0 ? "\(pounds(-$0)) lb less help" : "+\(pounds($0)) lb" }
    }

    /// "Barbell back squat, 3 sets of 6 to 8, 95 pounds one side, up 5 pounds."
    func spoken(_ lift: TodayModel.Lift) -> String {
        let parts: [String?] = switch lift.state {
        case .finished: [logged(lift).replacing("×", with: "by")]
        case .skipped: ["skipped today"]
        case .halfDone(let left): [setsLeft(left), spokenWeight(lift)]
        case .putOff: ["later", spokenPlan(lift), spokenWeight(lift)]
        case .toDo: [spokenPlan(lift), spokenWeight(lift)]
        }
        return ([lift.exercise.name] + parts.compactMap { $0 }).joined(separator: ", ") + "."
    }

    private func spokenPlan(_ lift: TodayModel.Lift) -> String {
        func range(_ range: IntRange) -> String {
            range.low == range.high ? "\(range.low)" : "\(range.low) to \(range.high)"
        }
        let sets = lift.sets.high == 1 ? "1 set" : "\(range(lift.sets)) sets"
        let unit = lift.target.kind == .reps ? "" : " \(session.unit(lift.target.kind))"
        return "\(sets) of \(range(lift.target.range))\(unit)\(lift.exercise.perSide == true ? " each side" : "")"
    }

    private func spokenWeight(_ lift: TodayModel.Lift) -> String? {
        guard let shown = weight(lift) else { return nil }
        guard let weight = lift.load.weight else { return shown }
        let change = lift.load.change.map { "\($0 < 0 ? "down" : "up") \(pounds(abs($0))) pounds" }
        return [spokenPounds(weight, load: lift.exercise.load, loadedWith: lift.loadedWith), change]
            .compactMap { $0 }
            .joined(separator: ", ")
    }
}
