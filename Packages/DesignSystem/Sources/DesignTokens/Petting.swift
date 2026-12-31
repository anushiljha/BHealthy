/// How Home's cat takes being petted (docs/specs/easter-eggs.md), from how far a
/// finger has stroked her. Plain arithmetic, so it's tested without a screen.
public struct Petting: Sendable, Equatable {
    public enum Mood: Sendable, Equatable {
        case still, purring, onHerBack
    }

    /// Points of stroking before she purrs: past any slip of the thumb.
    public static let purrsAfter = 60.0
    /// And before she rolls over: about four strokes there and back.
    public static let rollsAfter = 640.0
    /// She stays as she is this long after the finger has gone, in seconds.
    public static let linger = 2.5

    public private(set) var mood = Mood.still
    private var stroked = 0.0

    public init() {}

    /// The finger moved on by `distance`. `canRoll` is false when her paws are full.
    public mutating func stroke(_ distance: Double, canRoll: Bool = true) {
        stroked += max(0, distance)
        if stroked >= Self.rollsAfter, canRoll {
            mood = .onHerBack
        } else if stroked >= Self.purrsAfter {
            mood = .purring
        }
    }

    /// Nobody is petting her any more.
    public mutating func rest() {
        self = Petting()
    }
}
