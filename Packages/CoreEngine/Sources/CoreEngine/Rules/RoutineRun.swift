/// The home routine under way: which moves are behind you, and whether you did them.
/// Codable, so one interrupted by a closed app goes on where it was.
public struct RoutineRun: Codable, Sendable, Equatable {
    public let moves: Int
    /// The moves behind you, first to last: true for one you did.
    public private(set) var passed: [Bool] = []

    public init(moves: Int) {
        self.moves = moves
    }

    /// The move on the card, from 0. Nil once all are behind you.
    public var move: Int? { passed.count < moves ? passed.count : nil }

    public var done: Int { passed.count { $0 } }

    public mutating func pass(done: Bool) {
        guard move != nil else { return }
        passed.append(done)
    }

    /// Passes over everything left.
    public mutating func skipRest() {
        passed += Array(repeating: false, count: moves - passed.count)
    }
}
