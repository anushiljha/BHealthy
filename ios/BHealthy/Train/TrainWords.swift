import CoreEngine
import Foundation
import Persistence

/// The Train tab's words, worked out from the engine's values. Kept apart from the
/// views so the lists and VoiceOver say the same things.
struct TrainWords {
    let today: Day

    // MARK: Exercises

    /// On a tile's landing: "+45 lb", "25 lb less" of an assist machine's help, or
    /// "+4 reps" with no weight. Nil with nothing gained.
    func gain(_ row: ExerciseRow) -> String? {
        switch row.gain {
        case nil: nil
        case .weight(let lb): row.history.load == .assistance ? "\(pounds(lb)) lb less" : "+\(pounds(lb)) lb"
        case .count(let more): "+\(more) \(unit(more, row.target.kind))"
        }
    }

    private func unit(_ count: Int, _ kind: TargetKind) -> String {
        switch kind {
        case .reps: count == 1 ? "rep" : "reps"
        case .seconds: "s"
        case .meters: "m"
        case .steps: count == 1 ? "step" : "steps"
        }
    }

    /// "Leg press, 90 pounds one side, up 45 pounds."
    func spoken(_ row: ExerciseRow) -> String {
        guard let latest = row.latest else { return "\(row.name), not done yet." }
        let now = row.history.isUnloaded
            ? spokenCount(latest.finalCount, row.target.kind) : spokenWeight(latest.weight, row.history)
        let gain: String? = switch row.gain {
        case nil: nil
        case .weight(let lb):
            row.history.load == .assistance ? "\(pounds(lb)) pounds less than at first" : "up \(pounds(lb)) pounds"
        case .count(let more): "up \(spokenCount(more, row.target.kind))"
        }
        return [row.name, now, gain].compactMap { $0 }.joined(separator: ", ") + "."
    }

    private func spokenWeight(_ weight: Double, _ history: ExerciseHistory) -> String {
        let lb = "\(pounds(weight)) pounds"
        return switch (history.load, history.loadedWith) {
        case (.assistance, _): "\(lb) of help"
        case (.bodyweight, _): "\(lb) added"
        case (.perHand, _): "\(lb) each hand"
        case (.total, .plates): "\(lb) one side"
        case (.total, _): lb
        }
    }

    private func spokenCount(_ count: Int, _ kind: TargetKind) -> String {
        switch kind {
        case .reps: counted(count, "rep", "reps")
        case .seconds: counted(count, "second", "seconds")
        case .meters: counted(count, "meter", "meters")
        case .steps: counted(count, "step", "steps")
        }
    }

    // MARK: Sessions

    /// "March", or "March 2026" for another year.
    func month(_ day: Day) -> String {
        day.date.formatted(day.year == today.year ? .dateTime.month(.wide) : .dateTime.month(.wide).year())
    }

    /// "Fri, Mar 19".
    func date(_ day: Day) -> String {
        day.date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
    }

    /// "Workout B, 54 min".
    func line(_ session: SessionSummary) -> String {
        "\(session.workout), \(session.minutes) min"
    }

    /// "1 set below target". Nil when every set reached it.
    func below(_ session: SessionSummary) -> String? {
        session.failedSets > 0 ? "\(counted(session.failedSets, "set", "sets")) below target" : nil
    }

    /// "Friday, March 19, Workout B, 54 minutes, 1 set below target."
    func spoken(_ session: SessionSummary) -> String {
        [
            session.day.date.formatted(.dateTime.weekday(.wide).month(.wide).day()),
            session.workout, counted(session.minutes, "minute", "minutes"), session.gym.map { "at \($0)" },
            below(session),
        ]
        .compactMap { $0 }
        .joined(separator: ", ") + "."
    }

    /// "12 days left" to put a deleted session back, at least one.
    func daysLeft(_ session: PastSession, at now: Date = .now) -> String? {
        session.deletedAt.map { deleted in
            let days = now.timeIntervalSince(deleted) / 86_400
            let left = Int((Double(AppDatabase.daysKeptAfterDeleting) - days).rounded(.up))
            return "\(counted(max(1, left), "day", "days")) left"
        }
    }
}
