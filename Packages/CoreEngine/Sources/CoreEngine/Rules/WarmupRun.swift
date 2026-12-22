/// How far you are through a warm-up: its moves one at a time, then the lighter
/// sets of the lift you start with. Nothing in it is logged or stored.
public struct WarmupRun: Sendable, Equatable {
    /// What's on the card, counted from 0.
    public enum Step: Sendable, Equatable {
        case move(Int)
        case lighterSet(Int)
    }

    public let moves: Int
    /// The moves behind you, first to last: true for one you did, false for one
    /// you passed over.
    public private(set) var passed: [Bool] = []
    /// The lighter sets behind you, done or passed over.
    public private(set) var lighterSetsPassed = 0
    private var isSkipped = false

    public init(moves: Int) {
        self.moves = moves
    }

    /// What to do now, or nil once the warm-up is over. `lighterSets` is how many
    /// the lift you start with has.
    public func step(lighterSets: Int) -> Step? {
        if isSkipped { return nil }
        if passed.count < moves { return .move(passed.count) }
        return lighterSetsPassed < lighterSets ? .lighterSet(lighterSetsPassed) : nil
    }

    /// Goes on from the step on the card, done or passed over.
    public mutating func pass(done: Bool) {
        if passed.count < moves {
            passed.append(done)
        } else {
            lighterSetsPassed += 1
        }
    }

    /// Passes over everything left, the lighter sets included.
    public mutating func skipRest() {
        isSkipped = true
    }

    /// Another lift is first now, so its own lighter sets start from the top.
    public mutating func restartLighterSets() {
        lighterSetsPassed = 0
    }

    public var isStarted: Bool {
        !passed.isEmpty || lighterSetsPassed > 0 || isSkipped
    }

    public var movesLeft: Int {
        isSkipped ? 0 : moves - passed.count
    }
}
