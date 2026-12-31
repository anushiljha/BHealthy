import CoreEngine
import DesignTokens
import Foundation

/// The walk-run's words, kept apart from the views so the screen, Today, the alerts and
/// VoiceOver say the same things.
struct RunWords {
    let plan: WalkRun

    // MARK: Times

    /// "45 s", "1 min", "2½ min", or "3:07" for anything between. The space never breaks,
    /// so a number stays with its unit.
    static func length(_ seconds: Int) -> String {
        let halves = seconds / 30
        guard seconds >= 60 else { return "\(seconds)\u{A0}s" }
        guard seconds.isMultiple(of: 30) else { return SessionWords.clock(seconds) }
        return "\(halves / 2)\(halves.isMultiple(of: 2) ? "" : "½")\u{A0}min"
    }

    // MARK: A stage

    /// "5 × 1 min jog, 2½ min walk", or "25 min jog, no breaks".
    static func rounds(_ stage: RunStage) -> String {
        let jog = "\(length(stage.jogSeconds)) jog"
        guard stage.walkSeconds > 0 else { return "\(jog), no breaks" }
        let round = "\(jog), \(length(stage.walkSeconds)) walk"
        return stage.rounds == 1 ? round : "\(stage.rounds) × \(round)"
    }

    /// "Stage 2 of 6".
    func stage(_ index: Int) -> String {
        "Stage \(index + 1) of \(plan.stages.count)"
    }

    /// "Stage 2 of 6, run 1 of 3", or "Stage 2 of 6, once more" past its runs.
    func place(_ next: NextRun) -> String {
        let run = next.number <= plan.runsPerStage ? "run \(next.number) of \(plan.runsPerStage)" : "once more"
        return "\(stage(next.index)), \(run)"
    }

    /// "25½ min with the warm-up and cool-down".
    func whole(_ stage: RunStage) -> String {
        let ends = [
            plan.warmupSeconds > 0 ? "warm-up" : nil, plan.cooldownSeconds > 0 ? "cool-down" : nil,
        ].compactMap { $0 }
        let time = Self.length(plan.timeline(for: stage).seconds)
        return ends.isEmpty ? "\(time) in all" : "\(time) with the \(ends.joined(separator: " and "))"
    }

    /// Why to wait a day.
    func caution(_ caution: NextRun.Caution) -> String {
        switch caution {
        case .ranToday: "You ran today already. Legs do better with a day between runs."
        case .ranYesterday: "You ran yesterday. Legs do better with a day between runs."
        case .stillHealing: "Your last run hurt. Give it two days off before the next one."
        }
    }

    // MARK: A part

    static func name(_ kind: RunPart.Kind) -> String {
        switch kind {
        case .warmup: "Warm up"
        case .jog: "Jog"
        case .walk: "Walk"
        case .cooldown: "Cool down"
        }
    }

    /// "Round 2 of 5"; the ends of a run have no round, and neither has a single one.
    static func round(_ part: RunPart, of rounds: Int) -> String? {
        guard rounds > 1 else { return nil }
        return part.round.map { "Round \($0) of \(rounds)" }
    }

    /// "Then walk, 2½ min", or what comes after the last part.
    static func then(_ part: RunPart?) -> String {
        guard let part else { return "Then you're done" }
        return "Then \(name(part.kind).lowercased()), \(length(part.seconds))"
    }

    static func alertTitle(_ part: RunPart?) -> String {
        guard let part else { return "That's your run" }
        return "\(name(part.kind)), \(length(part.seconds))"
    }

    static func alertBody(_ part: RunPart?, rounds: Int) -> String {
        guard let part else { return "How did it feel?" }
        return round(part, of: rounds) ?? (part.kind == .cooldown ? "The jogging is done." : "Off you go.")
    }

    // MARK: After it

    static func feel(_ feel: RunFeel) -> String {
        switch feel {
        case .manageable: "Manageable"
        case .hard: "Hard"
        case .hurt: "It hurt"
        }
    }

    /// "5 min of jogging".
    static func jogging(_ run: LoggedRun) -> String {
        "\(length(run.joggedSeconds)) of jogging"
    }

    /// What a run leads to: "Next time, stage 3", or the same stage again.
    func after(_ run: LoggedRun, next: NextRun) -> String {
        let isSame = next.stage.id == run.stage.id
        guard isSame else { return "Next time, stage \(next.index + 1)" }
        guard next.number <= plan.runsPerStage else { return "Next time, stage \(next.index + 1) once more" }
        return "Next time, stage \(next.index + 1) again, run \(next.number) of \(plan.runsPerStage)"
    }

    /// "Tue, Dec 29".
    func date(_ run: LoggedRun) -> String { TodayWords.date(run.day) }

    /// "Stage 1, 5 min of jogging, manageable". A stage the plan has dropped goes unnamed.
    func line(_ run: LoggedRun) -> String {
        [
            plan.stages.firstIndex { $0.id == run.stage.id }.map { "Stage \($0 + 1)" },
            Self.jogging(run),
            run.feel.map { Self.feel($0).lowercased() },
        ]
        .compactMap { $0 }
        .joined(separator: ", ")
    }
}

/// The walk-run as Today shows it: a small island and two lines.
struct RunGlance {
    let title: String
    let line: String
    let patches: [IsleView.Patch]
    var pose: Mascot.Pose?

    init(plan: WalkRun, runs: [LoggedRun], underWay: RunStore.UnderWay?, today: Day, now: Double) {
        if let underWay {
            title = "Back to your run"
            line = "On now"
            patches = RunIsle.patches(underWay, at: now)
            pose = .idle
        } else if let done = runs.last(where: { $0.day == today }) {
            title = "Walk-run"
            line = "Done, \(RunWords.jogging(done))"
            patches = RunIsle.patches(done)
            pose = .asleep
        } else {
            let words = RunWords(plan: plan)
            let next = plan.nextRun(after: runs, on: today)
            let minutes = Int((Double(plan.timeline(for: next.stage).seconds) / 60).rounded())
            title = "Walk-run"
            line = "\(words.stage(next.index)), about \(minutes) min"
            patches = RunIsle.bare(next.stage)
        }
    }
}

/// What stands on a run's island: a plant for each round's jogging, as tall as how much
/// of it was done.
enum RunIsle {
    static func bare(_ stage: RunStage) -> [IsleView.Patch] {
        patches(jogged: Array(repeating: 0, count: stage.rounds), of: stage.jogSeconds) { _ in false }
    }

    static func patches(_ run: RunStore.UnderWay, at now: Double) -> [IsleView.Patch] {
        let timeline = run.timeline
        let here = run.clock.position(at: now, in: timeline)
        let jogs = timeline.parts.filter { $0.kind == .jog }
        return patches(jogged: run.clock.jogged(at: now, in: timeline), of: run.stage.jogSeconds) { round in
            here >= Double(jogs[round].end)
        }
    }

    /// A finished run keeps only its total, so its rounds fill from the first.
    static func patches(_ run: LoggedRun) -> [IsleView.Patch] {
        let each = run.stage.jogSeconds
        let jogged = (0..<run.stage.rounds).map { Double(min(each, max(0, run.joggedSeconds - $0 * each))) }
        return patches(jogged: jogged, of: each) { _ in false }
    }

    /// `isOver` says whether a round's jog is behind you: with none of it done, that's a
    /// stone and not bare soil.
    private static func patches(
        jogged: [Double], of seconds: Int, isOver: (Int) -> Bool
    ) -> [IsleView.Patch] {
        zip(jogged, FloatingIsle.workout(jogged.count)).enumerated().map { round, pair in
            let (done, spot) = pair
            // In fifths, so a plant steps up rather than being drawn again each second.
            let share = (done / Double(max(1, seconds)) * 5 + 0.001).rounded(.down) / 5
            guard done >= 1 else {
                return IsleView.Patch(id: round, spot: spot, growth: isOver(round) ? .stone : .soil)
            }
            return IsleView.Patch(
                id: round, spot: spot, growth: .plant(.forLift(round)), height: Plant.height(at: share)
            )
        }
    }
}
