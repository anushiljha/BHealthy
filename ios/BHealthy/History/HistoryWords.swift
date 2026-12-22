import CoreEngine
import Foundation

/// The history screen's words, worked out from its model. Kept apart from the
/// views so the chart, the rows and VoiceOver say the same things.
struct HistoryWords {
    let model: HistoryModel

    private var history: ExerciseHistory { model.history }
    private var isAssisted: Bool { history.load == .assistance }

    // MARK: Numbers

    func date(_ day: Day) -> String {
        day.date.formatted(.dateTime.month(.abbreviated).day())
    }

    /// "10–12 reps".
    func target(_ target: Target) -> String {
        SessionWords(program: model.program).target(target)
    }

    /// "225 lb", or "50 lb help" on an assist machine. Nil when nothing was
    /// ever added to a bodyweight exercise.
    func weight(_ value: Double) -> String? {
        guard !history.isUnloaded else { return nil }
        return "\(pounds(value)) lb" + (isAssisted ? " help" : "")
    }

    private func unit(_ count: Int) -> String {
        switch model.target.kind {
        case .reps: count == 1 ? "rep" : "reps"
        case .seconds: "s"
        case .meters: "m"
        case .steps: count == 1 ? "step" : "steps"
        }
    }

    private func signed(_ change: Int) -> String {
        change == 0 ? "=" : change > 0 ? "+\(change)" : "−\(-change)"
    }

    // MARK: The top

    /// How the weight is counted, under the exercise's name.
    var loadLine: String {
        switch (model.exercise.load, model.exercise.defaultLoadedWith) {
        case (.perHand, _): "One dumbbell’s weight"
        case (.total, .plates): "Plates on one side, without the bar"
        case (.total, .pin): "Total weight at the pin"
        case (.total, .dumbbell): "The one weight you hold"
        case (.assistance, _): "Help from the machine, so less is stronger"
        case (.bodyweight, _): "Your body, plus any weight you add"
        }
    }

    /// The large number, its unit, and the words after it: "+10", "lb",
    /// "since Sep 22". With no climb yet it's the weight itself, never a loss.
    var headline: (number: String, unit: String, note: String) {
        let climb = history.climb
        guard let first = climb.first, let last = climb.last else {
            // Only lighter weeks so far.
            guard let latest = history.entries.last else { return ("0", unit(0), "") }
            return history.isUnloaded
                ? ("\(latest.finalCount)", unit(latest.finalCount), "in a \(weekName(latest))")
                : (pounds(latest.weight), isAssisted ? "lb help" : "lb", "in a \(weekName(latest))")
        }
        let since = "since \(date(first.day))"
        if history.isUnloaded {
            let more = last.finalCount - first.finalCount
            if climb.count > 1, more > 0 { return ("+\(more)", unit(more), since) }
            return ("\(last.finalCount)", unit(last.finalCount), "in your final set")
        }
        guard let gain = history.gain, gain > 0 else {
            let isCurrent = climb.count > 1 && history.next != nil
            return (pounds(last.weight), isAssisted ? "lb help" : "lb", isCurrent ? "now" : "on \(date(last.day))")
        }
        return isAssisted ? (pounds(gain), "lb less help", since) : ("+\(pounds(gain))", "lb", since)
    }

    /// "4 steps up", or how many sessions there are when it hasn't stepped.
    var stepsLine: String {
        history.stepsUp > 0
            ? "\(counted(history.stepsUp, "step", "steps")) up"
            : counted(history.entries.count, "session", "sessions")
    }

    /// What comes next: "next time", then "227.5 lb". The second part is the
    /// one that stands out, and it's empty once the plan has dropped the
    /// exercise.
    var nextLine: (lead: String, value: String) {
        guard let next = history.next else { return ("no longer in your plan", "") }
        switch next.reason {
        case .topReached: return ("time for a", "harder version")
        case .deload: return ("easing back to", weight(next.weight ?? 0) ?? "")
        default:
            guard let weight = weight(next.weight ?? 0) else {
                return ("next time", "\(target(model.target)) again")
            }
            return ("next time", weight)
        }
    }

    // MARK: The chart

    /// The callout's second line's last words: "final +1", "new weight",
    /// "failed set" or "lighter week". Nil for a first session without a
    /// failed set.
    func remark(_ entry: ExerciseHistory.Entry) -> String? {
        if entry.isPickedWeek { return weekName(entry) }
        if entry.hasFailedSet { return "failed set" }
        if entry.isNewWeight { return "new weight" }
        return entry.finalChange.map { "final \(signed($0))" }
    }

    /// A picked week's own name: "lighter week".
    private func weekName(_ entry: ExerciseHistory.Entry) -> String {
        model.program.weekType(entry.weekType)?.name.lowercased() ?? "lighter week"
    }

    /// "Dec 15 · 225 lb".
    func calloutTitle(_ entry: ExerciseHistory.Entry) -> String {
        [date(entry.day), weight(entry.weight)].compactMap { $0 }.joined(separator: " · ")
    }

    /// "12 · 12 · 11", with a set's own weight where it differs.
    func sets(_ entry: ExerciseHistory.Entry) -> String {
        let counts = entry.logged.sets.map { set in
            set.weight == entry.weight ? "\(set.count)" : "\(pounds(set.weight))×\(set.count)"
        }
        let line = counts.joined(separator: " · ")
        switch model.target.kind {
        case .reps, .steps: return line
        case .seconds, .meters: return "\(line) \(unit(2))"
        }
    }

    /// The key's first entry: "final set 10 to 12".
    var fillKey: String {
        let target = model.target
        guard target.failsBelow < target.topFrom else { return "final set" }
        return "final set \(target.failsBelow) to \(target.topFrom)"
    }

    // MARK: Recent

    /// A row's chip: the step taken, or the final set's change.
    func chip(_ entry: ExerciseHistory.Entry) -> (text: String, isGain: Bool) {
        if entry.isPickedWeek { return ("lighter", false) }
        guard let weightChange = entry.weightChange, let finalChange = entry.finalChange else { return ("first", false) }
        if entry.isNewWeight {
            let amount = "\(weightChange > 0 ? "+" : "−")\(pounds(abs(weightChange))) lb"
            return (amount, history.stronger(weightChange) > 0)
        }
        return (signed(finalChange), finalChange > 0)
    }

    // MARK: Nothing yet

    var emptyTitle: String {
        "No stairs at \(target(model.target)) yet"
    }

    /// "Workout B uses this target. Its first step starts from your latest
    /// weight, 225 lb."
    var emptyLine: String {
        guard let next = history.next else { return "It's no longer in your plan." }
        let names = model.workouts.map(\.name)
        let uses = names.isEmpty
            ? ""
            : "\(names.formatted(.list(type: .and))) \(names.count == 1 ? "uses" : "use") this target. "
        guard let latest = next.weight, latest > 0 else {
            return uses + "Your first session here sets the first step."
        }
        return uses + "Its first step starts from your latest weight, \(pounds(latest)) lb."
    }

    // MARK: Read aloud

    /// "215 pounds on Sep 22 up to 225 on Dec 15, next time 227.5."
    var chartSummary: String {
        let climb = history.climb
        guard let first = climb.first, let last = climb.last else {
            return "\(counted(history.entries.count, "session", "sessions")), all in lighter weeks"
        }
        let next = nextLine.value.isEmpty ? nextLine.lead : "\(nextLine.lead) \(nextLine.value)"
        if history.isUnloaded {
            return "Final sets from \(first.finalCount) on \(date(first.day)) to "
                + "\(last.finalCount) \(unit(last.finalCount)) on \(date(last.day)), \(next)"
        }
        guard climb.count > 1, first.weight != last.weight else {
            return "\(pounds(last.weight)) pounds since \(date(first.day)), \(next)"
        }
        let direction = last.weight > first.weight ? "up" : "down"
        return "\(pounds(first.weight)) pounds on \(date(first.day)) \(direction) to "
            + "\(pounds(last.weight)) on \(date(last.day)), \(next)"
    }

    /// "Dec 15, 225 lb, sets 12, 12, 11, final +1".
    func spoken(_ entry: ExerciseHistory.Entry) -> String {
        let sets = "sets " + entry.logged.sets.map { "\($0.count)" }.joined(separator: ", ")
        return [date(entry.day), weight(entry.weight), sets, remark(entry)].compactMap { $0 }.joined(separator: ", ")
    }
}
