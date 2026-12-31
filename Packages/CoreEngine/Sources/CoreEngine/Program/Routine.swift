/// A short routine for home or a day off (docs/specs/home-routine.md): moves done one
/// after another, none of them logged as a set.
public struct Routine: Decodable, Sendable, Equatable {
    public let name: String
    public let minutes: Int?
    public let moves: [RoutineMove]
    public let notes: String?
}

public struct RoutineMove: Decodable, Sendable, Equatable {
    public let name: String
    /// How much, as written: "2 × 10".
    public let dose: String?
    public let cue: String?
    /// For a move you hold, which the app times.
    public let hold: Hold?
}

/// Holds of one length, one after another.
public struct Hold: Decodable, Sendable, Equatable {
    /// Time to get into position before each hold, and to change sides.
    public static let settleSeconds = 5

    public enum Step: Sendable, Equatable {
        /// Getting ready for a hold, counted from 1.
        case settle(Int, secondsLeft: Int)
        case hold(Int, secondsLeft: Int)
        case over
    }

    public let seconds: Int
    public let times: Int

    public init(seconds: Int, times: Int) {
        self.seconds = seconds
        self.times = times
    }

    /// How long all of it takes, from the start of the first count-in.
    public var totalSeconds: Int { times * (Self.settleSeconds + seconds) }

    /// Where you are `elapsed` seconds in. The seconds left are never 0: at 0 the next
    /// step has begun.
    public func step(at elapsed: Double) -> Step {
        let elapsed = max(0, elapsed)
        let round = Double(Self.settleSeconds + seconds)
        let index = Int(elapsed / round)
        guard index < times else { return .over }
        let into = elapsed - Double(index) * round
        let settle = Double(Self.settleSeconds)
        return into < settle
            ? .settle(index + 1, secondsLeft: Int((settle - into).rounded(.up)))
            : .hold(index + 1, secondsLeft: Int((round - into).rounded(.up)))
    }

    /// Seconds from the start at which something changes: a hold starts, a hold ends.
    public var changes: [Double] {
        (0..<times).flatMap { index -> [Double] in
            let start = index * (Self.settleSeconds + seconds) + Self.settleSeconds
            return [Double(start), Double(start + seconds)]
        }
    }
}
