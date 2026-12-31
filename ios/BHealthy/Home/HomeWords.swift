import CoreEngine
import Foundation

/// Home's words. They say what happened, stay kind, offer one next step and
/// leave the choice open. A missed day or week is never mentioned.
struct HomeWords {
    let model: HomeModel

    private var today: Day { model.today }
    private var words: TodayWords? {
        model.program.map { TodayWords(program: $0, today: today) }
    }

    // MARK: The scene

    /// "Evening, Sam", or "Evening" without a name.
    func greeting(hour: Int) -> String {
        let time = switch hour {
        case 5..<12: "Morning"
        case 12..<17: "Afternoon"
        case 17..<21: "Evening"
        default: "Late one"
        }
        return model.name.map { "\(time), \($0)" } ?? time
    }

    /// Up to two lines, broken where it reads best.
    var headline: String {
        switch model.moment {
        case .sessionOpen: return "Right where\nyou left off."
        case .noPlan: return "Let's get\nyour plan in."
        case .firstDay: return "Ready when\nyou are."
        case .firstOneBack: return "First one back\nis the hard one."
        case .weekMade: return "That makes\nyour week."
        case .fullWeekMade: return "A full week."
        case .doneToday: return "That's a step up."
        case .backAfterBreak: return "Good to see\nyou again."
        case .restDay: return "Rest day.\nYou earned it."
        case .afterHardSession:
            guard let last = model.lastLift, last.days(until: today) < 7 else { return "Last time was\na hard one." }
            return "\(last.date.formatted(.dateTime.weekday(.wide))) was\na hard one."
        case .newWeek: return "New week,\nfresh steps."
        case .outOfReach: return "A lift today\nstill counts."
        case .nearlyThere: return "One more lift\nmakes your week."
        case .goodWeek: return "Good week, done."
        case .fullWeek: return "Full week, done."
        case .anyOtherDay:
            guard let week = model.week, !week.lifts.isEmpty else {
                return "\(lifts(model.target.floor)) \(model.target.floor == 1 ? "makes" : "make")\na good week."
            }
            return "\(moreLifts(week.toGood))\n\(week.toGood == 1 ? "makes" : "make") your week."
        }
    }

    /// One supporting line, or nil when the headline says it all.
    var line: String? {
        if let laurel = model.laurelToday { return first(laurel) }
        let own: String? = switch model.moment {
        case .sessionOpen: openLine
        case .noPlan: "BHealthy trains from your own plan file."
        case .firstDay: "Today just finds your starting weights."
        case .firstOneBack: "You did it. That one's gold."
        case .weekMade: nextLetter.map { "Enjoy it. \($0) can wait." } ?? "Enjoy it."
        case .fullWeekMade: "That's every step."
        case .doneToday: moreLine(offering: false)
        case .backAfterBreak:
            model.garden.earned.isEmpty ? "Today plants a gold one." : "Your garden kept. Today plants a gold one."
        case .restDay: "Resting is part of the plan."
        case .afterHardSession: "Everyone has those. Lighter still counts."
        case .newWeek:
            "\(lifts(model.target.floor)) \(model.target.floor == 1 ? "makes" : "make") it a good one."
        case .outOfReach: "Weeks don't have to be perfect."
        case .goodWeek: moreLine(offering: true)
        case .fullWeek: "Anything more is extra."
        case .nearlyThere, .anyOtherDay: nil
        }
        switch model.moment {
        case .nearlyThere, .anyOtherDay, .newWeek, .goodWeek: return news ?? own
        default: return own
        }
    }

    /// "Barbell back squat: your first 45 a side."
    private func first(_ laurel: Laurel) -> String {
        let what = switch laurel.first {
        case .plateASide: "your first \(pounds(Laurel.plate)) a side"
        case .noHelp: "your first with no help"
        }
        return "\(exerciseName(laurel.exercise)): \(what)."
    }

    /// What a flower says when it's asked: "Week of Nov 16", "Three lifts".
    func flowerNote(_ flower: Garden.Flower) -> (when: String, what: String) {
        switch flower {
        case .week(let monday, let lifts):
            let when = switch monday.days(until: today.startOfWeek) {
            case 0: "This week"
            case 7: "Last week"
            default: "Week of \(dated(monday))"
            }
            return (when, self.lifts(lifts))
        case .comeback(let day):
            return (day == today ? "Today" : dated(day), "The day you came back")
        }
    }

    /// "Nov 16", with its year once it's long enough ago to be mistaken for this one.
    private func dated(_ day: Day) -> String {
        let style = Date.FormatStyle.dateTime.month(.abbreviated).day()
        return day.date.formatted(day.days(until: today) < 300 ? style : style.year())
    }

    /// The repair offer first, then a lift that goes up today.
    private var news: String? {
        if let run = model.steady.repairs, run >= SteadyWeeks.shownFrom {
            return "A full week brings back your \(run)."
        }
        guard let rise = model.rise, let exercise = model.program?.exercise(rise.exercise) else { return nil }
        if exercise.load == .assistance {
            return "\(exercise.name) needs just \(pounds(rise.weight)) lb of help today."
        }
        return "\(exercise.name) goes up to \(pounds(rise.weight)) lb today."
    }

    /// What more would make of the week, while it still can.
    private func moreLine(offering: Bool) -> String? {
        guard let week = model.week, !week.isFull else { return nil }
        let toGo = week.isGood ? week.toFull : week.toGood
        guard toGo <= week.daysLeft else { return nil }
        if !week.isGood {
            return "\(moreLifts(toGo)) \(toGo == 1 ? "makes" : "make") your week."
        }
        let line = "\(number(toGo)) more \(toGo == 1 ? "makes" : "make") it a full one"
        return offering ? line + ", if you like." : line + "."
    }

    /// Under the flowers: the run of good weeks, or the first day's note.
    var groundNote: String? {
        if model.moment == .firstDay { return "Plan's in" }
        guard model.steady.count >= SteadyWeeks.shownFrom else { return nil }
        return "\(model.steady.count) weeks steady"
    }

    /// The scene read aloud: "This week: one lift, Workout C on Monday. One
    /// more lift makes your week. 6 weeks steady."
    var sceneSentence: String {
        guard let week = model.week, let words else { return "Your week starts once a plan is in." }
        var parts: [String]
        if week.lifts.isEmpty {
            parts = ["This week: no lifts yet."]
        } else {
            let done = week.lifts.map {
                "\(words.workoutName($0.workout)) on \($0.day.date.formatted(.dateTime.weekday(.wide)))"
            }
            parts = ["This week: \(lifts(week.lifts.count).lowercased()), \(done.formatted(.list(type: .and)))."]
        }
        if let more = moreLine(offering: false) {
            parts.append(more)
        } else if week.isFull {
            parts.append("A full week.")
        }
        if let groundNote { parts.append(groundNote + ".") }
        if model.laurel != nil { parts.append("The cat is wearing a laurel.") }
        return parts.joined(separator: " ")
    }

    // MARK: The button

    /// "Main gym, about 55 min", or what a picked week changes.
    func startDetail(_ next: UpNext) -> String {
        var parts = [model.gym?.name].compactMap { $0 }
        if next.pick != nil {
            parts.append("about \(RulesEngine.lighterWeekPercent)% lighter")
        } else if let minutes = model.program?.workout(next.workout)?.minutes {
            parts.append("about \(minutes) min")
        }
        return parts.joined(separator: ", ")
    }

    func restartDetail(_ question: RestartQuestion, carryOn: UpNext) -> String {
        "Start over at \(letter(question.rotationWorkout)), or carry on with \(letter(carryOn.rotationWorkout))"
    }

    /// "52 min, 26 sets".
    func doneDetail(_ done: DoneToday) -> String {
        let sets = counted(done.session.loggedSetCount, "set", "sets")
        return model.minutesToday.map { "\($0) min, \(sets)" } ?? sets
    }

    func openDetail(_ session: LoggedSession) -> String {
        words?.openLine(session) ?? ""
    }

    func letter(_ rotationWorkout: String) -> String { words?.letter(rotationWorkout) ?? "?" }
    func workoutName(_ id: String) -> String { words?.workoutName(id) ?? id }
    func exerciseName(_ id: String) -> String { words?.exerciseName(id) ?? id }

    // MARK: The sections

    /// "+7.5 lb", or on an assist machine "10 lb less help".
    func gain(_ climb: Climb) -> String {
        climb.change < 0 ? "\(pounds(-climb.change)) lb less help" : "+\(pounds(climb.change)) lb"
    }

    func since(_ climb: Climb) -> String {
        "since \(climb.since.date.formatted(.dateTime.month(.abbreviated).day()))"
    }

    /// "65 lb twice now. Try one more rep before adding weight."
    func nudge(_ stall: Stall) -> String {
        let load = model.program?.exercise(stall.exercise)?.load
        let times = stall.sessions == 2 ? "twice" : "\(number(stall.sessions).lowercased()) times"
        let more = switch stall.target.kind {
        case .reps: "one more rep"
        case .seconds: "a few more seconds"
        case .meters: "a few more meters"
        case .steps: "a few more steps"
        }
        if load == .assistance {
            let held = "\(pounds(stall.weight)) lb of help \(times) now."
            if let eased = stall.easesTo {
                return "\(held) Next time it's \(pounds(eased)) lb, to build back up."
            }
            return "\(held) Try \(more) before taking any away."
        }
        guard stall.weight > 0 else { return "The same \(times) now. Try \(more)." }
        let held = "\(pounds(stall.weight)) lb \(times) now."
        if let eased = stall.easesTo {
            return "\(held) Next time it eases to \(pounds(eased)) lb, to build back up."
        }
        return "\(held) Try \(more) before adding weight."
    }

    var weightTitle: String {
        guard let weight = model.weight else { return "Not logged yet" }
        let pounds = weight.average ?? weight.latest.pounds
        let unit = model.weightUnit
        return "\(unit.shown(pounds).formatted(.number.precision(.fractionLength(1)))) \(unit.symbol)"
    }

    var weightDetail: String {
        guard let weight = model.weight else { return "Weigh in when you feel like it" }
        return weight.average == nil ? "Last entry, \(weight.latest.day.spoken(from: today))" : "7-day average"
    }

    // MARK: Pieces

    private var openLine: String? {
        guard case .sessionOpen(let session, _)? = model.card else { return nil }
        return words.map { $0.openLine(session) + "." }
    }

    private var nextLetter: String? {
        guard case .doneToday(let done)? = model.card else { return nil }
        return letter(done.next.rotationWorkout)
    }

    private func lifts(_ count: Int) -> String {
        "\(number(count)) \(count == 1 ? "lift" : "lifts")"
    }

    private func moreLifts(_ count: Int) -> String {
        "\(number(count)) more \(count == 1 ? "lift" : "lifts")"
    }

    /// Small counts as words, which a headline starts with.
    private func number(_ count: Int) -> String {
        let names = ["No", "One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine"]
        return names.indices.contains(count) ? names[count] : "\(count)"
    }
}
