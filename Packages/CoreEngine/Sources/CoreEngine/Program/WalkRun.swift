/// The plan's running half (docs/specs/walk-run.md): stages that start with a little
/// jogging between walks and end without a break.
public struct WalkRun: Decodable, Sendable, Equatable {
    public let warmupSeconds: Int
    public let cooldownSeconds: Int
    /// Whole runs at a stage before the next one is suggested.
    public let runsPerStage: Int
    public let stages: [RunStage]
    public let cues: RunCues?
    public let notes: String?
}

/// Rounds of a jog and then a walk.
public struct RunStage: Codable, Sendable, Equatable, Identifiable {
    public let id: String
    public let rounds: Int
    public let jogSeconds: Int
    /// 0 when there's no walk between jogs, or after the only one.
    public let walkSeconds: Int

    private enum CodingKeys: String, CodingKey {
        case id, rounds, jogSeconds, walkSeconds
    }

    public init(id: String, rounds: Int, jogSeconds: Int, walkSeconds: Int = 0) {
        self.id = id
        self.rounds = rounds
        self.jogSeconds = jogSeconds
        self.walkSeconds = walkSeconds
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        rounds = try container.decode(Int.self, forKey: .rounds)
        jogSeconds = try container.decode(Int.self, forKey: .jogSeconds)
        walkSeconds = try container.decodeIfPresent(Int.self, forKey: .walkSeconds) ?? 0
    }

    /// All its jogging, in seconds.
    public var jogging: Int { rounds * jogSeconds }
}

/// A line of advice for each kind of part.
public struct RunCues: Decodable, Sendable, Equatable {
    public let warmup: String?
    public let jog: String?
    public let walk: String?
    public let cooldown: String?
}

/// One stretch of a run: one thing to do, from one time to another.
public struct RunPart: Sendable, Equatable {
    public enum Kind: Sendable, Equatable {
        case warmup, jog, walk, cooldown
    }

    public let kind: Kind
    /// Which round it belongs to, from 1. Nil for the warm-up and the cool-down.
    public let round: Int?
    /// Seconds from the start of the run.
    public let start: Int
    public let seconds: Int

    public var end: Int { start + seconds }
}

extension WalkRun {
    /// The advice for a part, if the plan has any.
    public func cue(for kind: RunPart.Kind) -> String? {
        switch kind {
        case .warmup: cues?.warmup
        case .jog: cues?.jog
        case .walk: cues?.walk
        case .cooldown: cues?.cooldown
        }
    }

    public func timeline(for stage: RunStage) -> RunTimeline {
        RunTimeline(stage: stage, warmupSeconds: warmupSeconds, cooldownSeconds: cooldownSeconds)
    }
}
