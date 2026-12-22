/// Reps as paw prints, in rows of five: how many there are, and which one is
/// under a finger.
public struct PawGrid: Sendable, Equatable {
    public static let perRow = 5
    /// More reps than this are typed.
    public static let most = 20

    public let prints: Int

    /// Enough whole rows to reach `count` and the top of the target.
    public init(reaching count: Int, top: Int) {
        let reach = min(Self.most, max(count, top, 1))
        prints = (reach + Self.perRow - 1) / Self.perRow * Self.perRow
    }

    public var rows: Int { prints / Self.perRow }

    /// The count a touch means: the print it's on, and everything before it. Past
    /// an edge it means the print nearest.
    public func count(atX x: Double, y: Double, width: Double, height: Double) -> Int {
        guard width > 0, height > 0 else { return 1 }
        let column = min(max(Int(x / width * Double(Self.perRow)), 0), Self.perRow - 1)
        let row = min(max(Int(y / height * Double(rows)), 0), rows - 1)
        return row * Self.perRow + column + 1
    }
}
