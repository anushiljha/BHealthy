/// A stage laid out end to end: the warm-up, each round's jog and walk, the
/// cool-down. A part that takes no time isn't there.
public struct RunTimeline: Sendable, Equatable {
    public let stage: RunStage
    public let parts: [RunPart]

    public init(stage: RunStage, warmupSeconds: Int, cooldownSeconds: Int) {
        self.stage = stage
        var parts: [RunPart] = []
        func add(_ kind: RunPart.Kind, _ seconds: Int, round: Int? = nil) {
            guard seconds > 0 else { return }
            parts.append(RunPart(kind: kind, round: round, start: parts.last?.end ?? 0, seconds: seconds))
        }
        add(.warmup, warmupSeconds)
        for round in 1...max(1, stage.rounds) {
            add(.jog, stage.jogSeconds, round: round)
            add(.walk, stage.walkSeconds, round: round)
        }
        add(.cooldown, cooldownSeconds)
        self.parts = parts
    }

    /// The whole run, in seconds.
    public var seconds: Int { parts.last?.end ?? 0 }

    /// The place in `parts` of the one at `position` seconds in, or nil once the run
    /// is over. A part's last moment belongs to the next one.
    public func index(at position: Double) -> Int? {
        parts.firstIndex { position < Double($0.end) }
    }
}

/// Where you are in a run. It holds a position and the moment that position was true,
/// so it's right however long the app was asleep.
///
/// The engine has no clock: `now` comes in as seconds, counted from any fixed moment.
public struct RunClock: Codable, Sendable, Equatable {
    /// Seconds into the timeline, as of `since`.
    private var position = 0.0
    /// When the clock was last let go. Nil while it's paused.
    private var since: Double?
    /// The stretches jumped over, from and to a position.
    private var skips: [Skip] = []

    private struct Skip: Codable, Equatable {
        let from: Double
        let to: Double
    }

    /// Starts at the beginning.
    public init(startingAt now: Double) {
        since = now
    }

    public var isPaused: Bool { since == nil }

    /// Seconds into `timeline`, no further than its end.
    public func position(at now: Double, in timeline: RunTimeline) -> Double {
        let ahead = since.map { max(0, now - $0) } ?? 0
        return min(position + ahead, Double(timeline.seconds))
    }

    public func isOver(at now: Double, in timeline: RunTimeline) -> Bool {
        position(at: now, in: timeline) >= Double(timeline.seconds)
    }

    /// When the run ends if it goes on like this. Nil while it's paused.
    public func end(of timeline: RunTimeline) -> Double? {
        since.map { $0 + Double(timeline.seconds) - position }
    }

    // MARK: Changing it

    public mutating func pause(at now: Double, in timeline: RunTimeline) {
        position = position(at: now, in: timeline)
        since = nil
    }

    public mutating func resume(at now: Double) {
        guard since == nil else { return }
        since = now
    }

    /// Goes on to the next part, or to the end from the last one. A paused clock
    /// stays paused.
    public mutating func skipPart(at now: Double, in timeline: RunTimeline) {
        let here = position(at: now, in: timeline)
        guard let index = timeline.index(at: here) else { return }
        let next = Double(timeline.parts[index].end)
        skips.append(Skip(from: here, to: next))
        position = next
        if since != nil { since = now }
    }

    // MARK: What was done

    /// Seconds jogged in each round by `now`, skipped jogging left out.
    public func jogged(at now: Double, in timeline: RunTimeline) -> [Double] {
        let here = position(at: now, in: timeline)
        return timeline.parts.filter { $0.kind == .jog }.map { jog in
            seconds(from: Double(jog.start), to: min(here, Double(jog.end)))
        }
    }

    /// Seconds the run has taken, without pauses or anything skipped.
    public func elapsed(at now: Double, in timeline: RunTimeline) -> Double {
        seconds(from: 0, to: position(at: now, in: timeline))
    }

    /// How much of a stretch was really run through.
    private func seconds(from start: Double, to end: Double) -> Double {
        guard end > start else { return 0 }
        let skipped = skips.reduce(0) { $0 + max(0, min($1.to, end) - max($1.from, start)) }
        return max(0, end - start - skipped)
    }

    // MARK: What's ahead

    /// A moment something changes: a part starts, or the run is over.
    public struct Change: Sendable, Equatable {
        /// Seconds from now.
        public let after: Double
        /// Nil for the end of the run.
        public let part: RunPart?
    }

    /// Every change still to come, soonest first. None while it's paused.
    public func changes(at now: Double, in timeline: RunTimeline) -> [Change] {
        guard !isPaused else { return [] }
        let here = position(at: now, in: timeline)
        guard here < Double(timeline.seconds) else { return [] }
        return timeline.parts.filter { Double($0.start) > here }
            .map { Change(after: Double($0.start) - here, part: $0) }
            + [Change(after: Double(timeline.seconds) - here, part: nil)]
    }
}
