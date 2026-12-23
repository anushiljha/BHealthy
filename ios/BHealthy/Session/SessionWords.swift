import CoreEngine
import DesignSystem
import Foundation
import Persistence
import SwiftUI

/// The live session's words, worked out from the engine's values. Kept apart
/// from the views so the list, the card and VoiceOver say the same things.
struct SessionWords {
    let program: Program

    // MARK: Names

    func workoutName(_ id: String) -> String {
        program.workout(id)?.name ?? id
    }

    func gymName(_ id: String) -> String {
        program.gym(id)?.name ?? id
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
        numbers(weight: weight, count: count, load: slot.exercise.load, kind: slot.live.target.kind)
    }

    func numbers(weight: Double, count: Int, load: Exercise.Load, kind: TargetKind) -> String {
        if load == .bodyweight && weight == 0 {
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

    /// "120 × 10, then 95 × 8": a set with its drops.
    func set(_ set: LiveSet, slot: SessionSlot) -> String {
        numbers(weight: set.weight, count: set.count, drops: set.drops, slot: slot)
    }

    /// The same, for the numbers of a set still to log.
    func numbers(_ draft: SessionStore.Draft, slot: SessionSlot) -> String {
        numbers(weight: draft.weight, count: draft.count, drops: draft.drops, slot: slot)
    }

    private func numbers(weight: Double, count: Int, drops: [Drop], slot: SessionSlot) -> String {
        ([Drop(weight: weight, count: count)] + drops)
            .map { numbers(weight: $0.weight, count: $0.count, slot: slot) }
            .joined(separator: ", then ")
    }

    /// "3+" for the most reps left.
    func rir(_ rir: Int) -> String {
        rir >= 3 ? "3+" : "\(rir)"
    }

    // MARK: The whole workout

    /// "3 × 6–8" or "2–3 × 30–45 s".
    func plan(_ slot: SessionSlot) -> String {
        plan(sets: slot.live.plannedSets, target: slot.live.target)
    }

    func plan(sets: IntRange, target: Target) -> String {
        let count = target.kind == .reps ? range(target.range) : self.target(target)
        return "\(range(sets)) × \(count)"
    }

    /// "90 × 8, 90 × 8, 90 × 7".
    func logged(_ slot: SessionSlot) -> String {
        logged(slot.live.loggedSets, load: slot.exercise.load, kind: slot.live.target.kind)
    }

    func logged(_ sets: [LoggedSet], load: Exercise.Load, kind: TargetKind) -> String {
        sets.map { numbers(weight: $0.weight, count: $0.count, load: load, kind: kind) }.joined(separator: ", ")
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
        case (.bodyweight, _): return "lb added"
        case (.perHand, _): return "lb each hand · \(both)"
        case (_, .plates): return "lb one side · \(both)"
        default: return "lb"
        }
    }

    /// Under a past session's name: "Fri, Mar 19, 54 min", then the gym when it isn't
    /// the plan's default.
    func pastLine(_ session: LiveSession) -> String {
        [
            session.day.date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()),
            session.minutes.map { "\($0) min" },
            session.gym == program.defaultGym?.id ? nil : gymName(session.gym),
        ]
        .compactMap { $0 }
        .joined(separator: ", ")
    }

    // MARK: The lift's card

    /// "Set 2 of 3": the lift's next set.
    func setLine(_ slot: SessionSlot) -> String {
        "Set \(slot.nextNumber) of \(slot.live.plannedSets.high)"
    }

    /// The line over the lift's name: "Set 2 of 3, last set 90 × 8".
    func cardLine(_ store: SessionStore, slot: SessionSlot) -> String {
        let number = store.openNumber
        switch store.mode {
        case .changing:
            return store.openDrop.map { "Changing set \(number), drop \($0 + 1)" } ?? "Changing set \(number)"
        case .takingBack:
            return "Set \(number) was skipped"
        case .logging:
            if let drop = store.openDrop { return "Set \(number), drop \(drop + 1)" }
            let set = setLine(slot)
            if let last = slot.live.sets.last {
                return "\(set), last set \(numbers(weight: last.weight, count: last.count, slot: slot))"
            }
            if let last = slot.suggestion.lastTime?.sets.first {
                return "\(set), last time \(numbers(weight: last.weight, count: last.count, slot: slot))"
            }
            return slot.exercise.load == .bodyweight ? "\(set), first time" : "\(set), first time, find a weight that fits"
        }
    }

    /// "Log set 3 with 1 drop".
    func logLabel(set number: Int, drops: Int) -> String {
        drops == 0 ? "Log set \(number)" : "Log set \(number) with \(counted(drops, "drop", "drops"))"
    }

    /// Under the reps: "reps, aim for 6–8", "seconds each side, aim for 30".
    func countCaption(_ slot: SessionSlot, aims: Bool = true) -> String {
        let side = slot.exercise.perSide == true ? " each side" : ""
        let counts = "\(unit(slot.live.target.kind))\(side)"
        return aims ? "\(counts), aim for \(range(slot.live.target.range))" : counts
    }

    /// What the count is, in full.
    func unit(_ kind: TargetKind) -> String {
        switch kind {
        case .reps: "reps"
        case .seconds: "seconds"
        case .meters: "meters"
        case .steps: "steps"
        }
    }

    /// How a set went, only when there's something to say: it beat last time's same
    /// set, or it fell short of the target.
    func outcome(_ result: SetResult, slot: SessionSlot) -> (text: String, color: Color)? {
        switch result {
        case .failed(let below):
            return ("below \(below)", .warn)
        case .harder(let lb):
            return (slot.exercise.load == .assistance ? "\(pounds(lb)) lb less help" : "+\(pounds(lb)) lb", .accentText)
        case .topOfRange(let more), .moreReps(let more):
            return ("+\(more) \(shortUnit(more, slot.live.target.kind))", .accentText)
        case .easier, .ties, .fewerReps, .firstTime, .firstTimeAtTop:
            return nil
        }
    }

    private func shortUnit(_ count: Int, _ kind: TargetKind) -> String {
        switch kind {
        case .reps: count == 1 ? "rep" : "reps"
        case .seconds: "s"
        case .meters: "m"
        case .steps: count == 1 ? "step" : "steps"
        }
    }

    /// What's left of a lift after its last set: "2 sets left".
    func progress(_ slot: SessionSlot) -> String {
        slot.live.lift.isFinished ? "all done" : setsLeft(slot.live.lift.setsLeft)
    }

    // MARK: Swapping

    /// Under a lift you could swap to: "Last time 40 × 10", "First time", or for the
    /// plan's own "From your plan, last time 90 × 8".
    func swapLine(_ choice: SwapChoice) -> String {
        let last = choice.lastTime.flatMap { last in
            last.sets.first.map {
                numbers(weight: $0.weight, count: $0.count, load: choice.exercise.load, kind: last.target.kind)
            }
        }
        if choice.isPlansOwn { return "From your plan, \(last.map { "last time \($0)" } ?? "first time")" }
        return last.map { "Last time \($0)" } ?? "First time"
    }

    /// Under Keep it from now on: where it holds, or that it doesn't.
    func keepLine(_ session: LiveSession, isOn: Bool) -> String {
        isOn ? "Every \(workoutName(session.workout)) at \(gymName(session.gym))" : "Off means just today"
    }

    // MARK: The scene

    /// Under a small island: "next", "next, 1 set left", "2 sets left" or "later".
    func skyLine(_ slot: SessionSlot, isNext: Bool) -> String {
        let isHalfDone = slot.live.sets.count + slot.live.skippedSets > 0
        let left = isHalfDone ? setsLeft(slot.live.lift.setsLeft) : nil
        if isNext { return ["next", left].compactMap { $0 }.joined(separator: ", ") }
        return left ?? "later"
    }

    /// The scene in one sentence: "Barbell back squat, 1 of 3 sets done. Next, Lat
    /// pulldown".
    func scene(_ slot: SessionSlot, next: SessionSlot?) -> String {
        let done = "\(slot.exercise.name), \(slot.live.sets.count) of \(slot.live.plannedSets.high) sets done"
        return next.map { "\(done). Next, \($0.exercise.name)" } ?? done
    }

    /// "Set 1, 90 by 8, change".
    func spoken(_ set: LiveSet, slot: SessionSlot) -> String {
        "Set \(set.number), \(spokenNumbers(set, slot: slot)), change"
    }

    /// "Last set, 90 by 8, +1 rep, Barbell back squat, 2 sets left".
    func spokenStrip(_ set: LiveSet, slot: SessionSlot, result: SetResult?) -> String {
        [
            "Last set", spokenNumbers(set, slot: slot), result.flatMap { outcome($0, slot: slot)?.text },
            slot.exercise.name, progress(slot),
        ]
        .compactMap { $0 }
        .joined(separator: ", ")
    }

    private func spokenNumbers(_ set: LiveSet, slot: SessionSlot) -> String {
        self.set(set, slot: slot).replacingOccurrences(of: "×", with: "by")
    }

    // MARK: Rest

    /// The notification's words as a rest ends: "Go · Lat pulldown".
    func restOver(next: SessionSlot?) -> String {
        next.map { "Go · \($0.exercise.name)" } ?? "Rest's over"
    }

    /// "1:05".
    static func clock(_ seconds: Int) -> String {
        "\(seconds / 60):" + (seconds % 60 < 10 ? "0" : "") + "\(seconds % 60)"
    }

    /// "1 minute, 5 seconds of rest left".
    static func spokenRest(_ seconds: Int) -> String {
        let time = Duration.seconds(seconds).formatted(.units(allowed: [.minutes, .seconds], width: .wide))
        return "\(time) of rest left"
    }
}
