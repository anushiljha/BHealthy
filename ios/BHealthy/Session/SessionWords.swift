import CoreEngine
import DesignSystem
import Foundation
import Persistence
import SwiftUI

/// The live session's words, worked out from the engine's values. Kept apart
/// from the views so the braid, the band and VoiceOver say the same things.
struct SessionWords {
    let program: Program

    // MARK: Names

    func workoutName(_ id: String) -> String {
        program.workout(id)?.name ?? id
    }

    func gymName(_ id: String) -> String {
        program.gym(id)?.name ?? id
    }

    /// "A1 Lat pulldown".
    func tagged(_ slot: SessionSlot) -> String {
        "\(slot.tag) \(slot.exercise.name)"
    }

    /// "Week 3 · Main gym", with the week type when it isn't the default.
    func subtitle(week: PlanWeek, gym: String) -> String {
        var parts = ["Week \(week.number)"]
        if week.type.id != program.weeks.defaultType {
            parts.append(week.type.name)
        }
        parts.append(gymName(gym))
        return parts.joined(separator: " · ")
    }

    // MARK: Numbers

    /// "8", "45 s", "400 m" or "1,200 steps".
    func count(_ count: Int, _ kind: TargetKind) -> String {
        switch kind {
        case .reps: "\(count)"
        case .seconds: "\(count) s"
        case .meters: "\(count) m"
        case .steps: "\(count) steps"
        }
    }

    /// "185 × 8"; on a bodyweight exercise with nothing added, "12 reps".
    func numbers(weight: Double, count: Int, slot: SessionSlot) -> String {
        let kind = slot.live.target.kind
        if slot.exercise.load == .bodyweight && weight == 0 {
            return kind == .reps ? "\(count) reps" : self.count(count, kind)
        }
        return "\(pounds(weight)) × \(self.count(count, kind))"
    }

    /// "8–12", or "15" when both ends are the same.
    private func range(_ range: IntRange) -> String {
        range.low == range.high ? "\(range.low)" : "\(range.low)–\(range.high)"
    }

    /// "8–12 reps", "15 reps", "30–45 s".
    func target(_ target: Target) -> String {
        let numbers = range(target.range)
        switch target.kind {
        case .reps: return "\(numbers) reps"
        case .seconds: return "\(numbers) s"
        case .meters: return "\(numbers) m"
        case .steps: return "\(numbers) steps"
        }
    }

    /// "↳ 160×7 · 140×6".
    func drops(_ drops: [Drop]) -> String {
        "↳ " + drops.map { "\(pounds($0.weight))×\($0.count)" }.joined(separator: " · ")
    }

    /// "3+" for the top chip.
    func rir(_ rir: Int) -> String {
        rir >= 3 ? "3+" : "\(rir)"
    }

    // MARK: The whole workout

    /// "3 × 6–8" or "2–3 × 30–45 s".
    func plan(_ slot: SessionSlot) -> String {
        let target = slot.live.target
        let count = target.kind == .reps ? range(target.range) : self.target(target)
        return "\(range(slot.live.plannedSets)) × \(count)"
    }

    /// "90 × 8, 90 × 8, 90 × 7".
    func logged(_ slot: SessionSlot) -> String {
        slot.live.sets.map { numbers(weight: $0.weight, count: $0.count, slot: slot) }.joined(separator: ", ")
    }

    func setsLeft(_ count: Int) -> String {
        "\(counted(count, "set", "sets")) left"
    }

    /// The warm-up's line: "6 moves, 10 min", "4 moves left", then how it went.
    /// `step` is nil once it's over.
    func warmupLine(_ warmup: Warmup, run: WarmupRun, step: WarmupRun.Step?, lighterSets: Int) -> String {
        let moves = counted(run.moves, "move", "moves")
        guard run.isStarted else {
            return warmup.minutes.map { "\(moves), \($0) min" } ?? moves
        }
        switch step {
        case .move: return "\(counted(run.movesLeft, "move", "moves")) left"
        case .lighterSet(let index): return "\(counted(lighterSets - index, "lighter set", "lighter sets")) left"
        case nil:
            let done = run.passed.filter { $0 }.count
            if done == run.moves { return "Done" }
            return done == 0 ? "Skipped today" : "\(done) of \(moves)"
        }
    }

    /// What a weight counts, under it: "lb one side · 180 both".
    func weightCaption(_ weight: Double, slot: SessionSlot) -> String {
        let both = "\(pounds(weight * 2)) both"
        switch (slot.exercise.load, slot.live.loadedWith) {
        case (.assistance, _): return "lb of help, less is harder"
        case (.perHand, _): return "lb each hand · \(both)"
        case (_, .plates): return "lb one side · \(both)"
        default: return "lb"
        }
    }

    // MARK: Results

    /// The line under the band's numbers, and its color.
    func resultLine(_ result: SetResult, slot: SessionSlot) -> (text: String, color: Color) {
        let assisted = slot.exercise.load == .assistance
        switch result {
        case .failed(let below):
            return ("Below \(below) · failed set", .warn)
        case .harder(let lb):
            return (assisted ? "\(pounds(lb)) lb less help than last time" : "+\(pounds(lb)) lb on last time", .accentText)
        case .easier(let lb):
            return (assisted ? "\(pounds(lb)) lb more help than last time" : "−\(pounds(lb)) lb on last time", .inkSoft)
        case .topOfRange, .firstTimeAtTop:
            let next = slot.exercise.load == .bodyweight ? "time for a harder version" : "add weight next time"
            return ("Top of range · \(next)", .accentText)
        case .moreReps(let more):
            return ("+\(more) \(unit(more, slot.live.target.kind)) on last time", .accentText)
        case .ties:
            return ("Ties last time", .ink)
        case .fewerReps(let fewer):
            return ("−\(fewer) on last time", .inkSoft)
        case .firstTime:
            return ("First time at this target", .inkSoft)
        }
    }

    /// The short result beside an island: "+1", "= last", "below 8".
    func shortResult(_ result: SetResult, slot: SessionSlot) -> String? {
        let assisted = slot.exercise.load == .assistance
        switch result {
        case .failed(let below): return "below \(below)"
        case .harder(let lb): return assisted ? "−\(pounds(lb)) lb help" : "+\(pounds(lb)) lb"
        case .easier(let lb): return assisted ? "+\(pounds(lb)) lb help" : "−\(pounds(lb)) lb"
        case .topOfRange(let more), .moreReps(let more): return "+\(more)"
        case .ties: return "= last"
        case .fewerReps(let fewer): return "−\(fewer)"
        case .firstTime, .firstTimeAtTop: return nil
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

    // MARK: Islands

    /// The second line beside a logged set: "RIR 1 · +1".
    func loggedLine(rir: Int?, short: String?) -> String {
        [rir.map { "RIR \(self.rir($0))" }, short].compactMap { $0 }.joined(separator: " · ")
    }

    /// "A1 set 2, 185 × 7, RIR 0, below 8, drops 160 × 7 and 140 × 6".
    func spoken(set: LiveSet, result: SetResult?, slot: SessionSlot, number: Int) -> String {
        var parts = ["\(slot.tag) set \(number)", numbers(weight: set.weight, count: set.count, slot: slot)]
        if let rir = set.rir { parts.append("RIR \(self.rir(rir))") }
        if let result, let short = shortResult(result, slot: slot) { parts.append(short) }
        if !set.drops.isEmpty {
            let drops = set.drops.map { "\(pounds($0.weight)) × \($0.count)" }
            parts.append("drops " + drops.joined(separator: " and "))
        }
        if let note = set.note { parts.append(note) }
        return parts.joined(separator: ", ")
    }

    // MARK: The main button

    /// "Log set 3 · Back squat".
    func logLabel(_ position: SetPosition, slot: SessionSlot) -> String {
        "Log set \(position.set) · \(slot.exercise.name)"
    }

    func saveLabel(_ position: SetPosition, slot: SessionSlot) -> String {
        "Save set \(position.set) · \(slot.exercise.name)"
    }

    /// "Next · A2 Lat pulldown" within a superset, "On to superset B" after it.
    func nextLabel(to next: SetPosition, from current: SetPosition, slot: SessionSlot, blockSize: Int) -> String {
        if next.block == current.block {
            return "Next · \(tagged(slot))"
        }
        let letter = Workout.blockLetter(next.block)
        return blockSize > 1 ? "On to superset \(letter)" : "On to \(letter) · \(slot.exercise.name)"
    }

    // MARK: Rest

    func restCaption(_ phase: RestClock.Phase, next: SessionSlot?) -> String {
        guard let next else {
            return phase == .resting ? "Rest" : "Rest's over"
        }
        switch phase {
        case .resting: return "Rest · then \(tagged(next))"
        case .okToGo: return "OK to go · \(tagged(next))"
        case .go: return "Go · \(tagged(next))"
        }
    }

    /// The mascot's bubble: the next slot's cue while resting, last time's
    /// numbers once it's time.
    func bubble(_ phase: RestClock.Phase, next: SessionSlot?, lastTime: LoggedSet?) -> String {
        guard let next else { return "Nice work. That's the lot." }
        if phase == .go {
            guard let lastTime else { return "Your turn." }
            return "Your turn. Last time \(numbers(weight: lastTime.weight, count: lastTime.count, slot: next))."
        }
        if let cue = next.planSlot?.cue { return cue }
        return "Up next: \(tagged(next))."
    }

    /// "1:05", or "+0:12" once the rest is over.
    func clock(_ secondsLeft: Int) -> String {
        let over = secondsLeft < 0
        let seconds = abs(secondsLeft)
        let text = "\(seconds / 60):" + (seconds % 60 < 10 ? "0" : "") + "\(seconds % 60)"
        return over ? "+" + text : text
    }
}

extension SetResult {
    var isFailed: Bool {
        if case .failed = self { return true }
        return false
    }
}
