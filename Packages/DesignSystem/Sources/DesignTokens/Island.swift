import Foundation

/// A point in a drawing, in points.
public struct IslandPoint: Sendable, Equatable {
    public let x: Double
    public let y: Double

    public init(_ x: Double, _ y: Double) {
        self.x = x
        self.y = y
    }
}

/// One cubic Bézier piece of a closed outline, from the previous piece's end.
public struct CurvePiece: Sendable, Equatable {
    public let control1: IslandPoint
    public let control2: IslandPoint
    public let end: IslandPoint
}

/// The islands on the live session's braid (see "Set islands" in
/// docs/specs/live-session.md): their size, which follows the work a set did,
/// and their outline, which is the same every time a set is drawn.
public enum Island {
    /// The width of a set as big as last time's final set.
    public static let widthAtLastTime = 42.0
    public static let minWidth = 30.0
    public static let maxWidth = 50.0
    /// A drop's islet is this share of the width its own volume would give.
    public static let isletShare = 0.55
    public static let minIsletWidth = 12.0
    /// Height of the ellipse as a share of the width, and its least half-height.
    public static let heightShare = 0.22
    public static let minHalfHeight = 4.0
    /// How far the side (`islandCliff`) shows under the top.
    public static let cliffDepth = 4.5

    // Drawing, from the round 12 mockup. An island is drawn in a canvas this
    // wide, as tall as its row, with its middle `topY` from the top.
    public static let canvasWidth = 120.0
    public static let topY = 26.0
    /// The drip under the side: from 3 below the middle, 55% of the half
    /// width either side, hanging half the width below.
    public static let dripStart = 3.0
    public static let dripSpread = 0.55
    public static let dripLength = 0.5
    /// Drop islets: the first 20 from the island toward the ribbon and 32
    /// down, each next one 16 further along and 10 lower.
    public static let isletStart = 20.0
    public static let isletSpacing = 16.0
    public static let isletY = 58.0
    public static let isletDrop = 10.0
    /// A set to come: a dashed outline.
    public static let outlineWidth = 1.5
    public static let dash = 3.0
    /// The flag for beating last time: a pole 15 high, 18% of the width along,
    /// with a pennant 10 by 6.
    public static let flagAlong = 0.18
    public static let flagPole = 15.0
    public static let flagPoleWidth = 1.5
    public static let flagWidth = 10.0
    public static let flagHeight = 6.0
    /// `islandRise`: from 55% of the size and 8 lower.
    public static let riseFromScale = 0.55
    public static let riseFrom = 8.0

    /// The island's width for a set of `volume`, against `reference`, last
    /// time's final set. Area carries the comparison, so the width grows with
    /// the square root of the ratio.
    public static func width(volume: Double, reference: Double) -> Double {
        guard reference > 0, volume > 0 else { return reference > 0 ? minWidth : widthAtLastTime }
        let width = widthAtLastTime * (volume / reference).squareRoot()
        return min(maxWidth, max(minWidth, width))
    }

    /// A drop's islet: 55% of what its own volume gives, at least 12.
    public static func isletWidth(volume: Double, reference: Double) -> Double {
        guard reference > 0, volume > 0 else { return minIsletWidth }
        let width = widthAtLastTime * (volume / reference).squareRoot() * isletShare
        return max(minIsletWidth, width)
    }

    /// The seed for a set's outline, from the session and the set's place in
    /// it, so a set keeps its shape across screens and relaunches.
    public static func seed(session: Int64, block: Int, slot: Int, set: Int, drop: Int = 0) -> Int {
        // Small primes keep neighbouring sets apart; the sum stays in Int.
        let mixed = (session % 10_007) * 7_919 + Int64(block) * 997 + Int64(slot) * 101 + Int64(set) * 13 + Int64(drop) * 3
        return Int(mixed % 233_280)
    }

    /// A smooth closed outline through eight points around an ellipse
    /// centred on `center`, each point pulled in or out by 88–108% by the
    /// seed. The first point is the start; the eight pieces close the loop.
    public static func outline(center: IslandPoint, width: Double, seed: Int) -> (start: IslandPoint, pieces: [CurvePiece]) {
        let radiusX = width / 2
        let radiusY = max(minHalfHeight, width * heightShare)
        var random = Pseudorandom(seed: seed)
        let count = 8
        let points = (0..<count).map { index -> IslandPoint in
            let angle = Double(index) / Double(count) * 2 * Double.pi
            let nudge = 0.88 + random.next() * 0.2
            return IslandPoint(center.x + cos(angle) * radiusX * nudge, center.y + sin(angle) * radiusY * nudge)
        }
        // Catmull-Rom through the points, as Bézier pieces.
        let pieces = (0..<count).map { index -> CurvePiece in
            let before = points[(index - 1 + count) % count]
            let from = points[index]
            let to = points[(index + 1) % count]
            let after = points[(index + 2) % count]
            return CurvePiece(
                control1: IslandPoint(from.x + (to.x - before.x) / 6, from.y + (to.y - before.y) / 6),
                control2: IslandPoint(to.x - (after.x - from.x) / 6, to.y - (after.y - from.y) / 6),
                end: to
            )
        }
        return (points[0], pieces)
    }

    /// The half-height of an island `width` wide.
    public static func halfHeight(width: Double) -> Double {
        max(minHalfHeight, width * heightShare)
    }
}

/// The mockups' small linear congruential generator: the same seed gives the
/// same numbers on every platform, which Swift's own random numbers don't.
struct Pseudorandom {
    private var state: Int

    init(seed: Int) {
        state = ((seed % 233_280) * 7_919 + 13) % 233_280
        if state < 0 { state += 233_280 }
    }

    /// A number from 0 up to, not including, 1.
    mutating func next() -> Double {
        state = (state * 9_301 + 49_297) % 233_280
        return Double(state) / 233_280
    }
}
