/// What grows on the live session's islands: a plant per logged set, and a
/// sprout per warm-up move.
public enum Plant: String, Sendable, CaseIterable {
    case pine, tulip, sunflower, mushroom, berry
    case sprout

    /// The kinds lifts are dealt, in the workout's order.
    public static let dealt: [Plant] = [.pine, .tulip, .sunflower, .mushroom, .berry]

    /// The kind the lift at `index` keeps all session, counted from 0 through the
    /// whole workout. The lifts of a pair always differ.
    public static func forLift(_ index: Int) -> Plant {
        dealt[index % dealt.count]
    }

    /// Plants are drawn on a square canvas this wide, in the island's own units,
    /// rooted at its middle and this far down.
    public static let canvas = 72.0
    public static let root = 68.0

    /// How tall a plant stands once `share` of its lift's sets are over, 1 being
    /// full grown. The first set already shows a plant, not a speck.
    public static func height(at share: Double) -> Double {
        0.35 + 0.65 * min(1, max(0, share))
    }
}

/// A place on an island's turf where a plant, a stone or bare soil goes, in the
/// island's own units.
public struct IsleSpot: Sendable, Equatable {
    public let x: Double
    public let y: Double
    /// The size of what stands there, 1 being the plant as drawn.
    public let scale: Double

    public init(x: Double, y: Double, scale: Double) {
        self.x = x
        self.y = y
        self.scale = scale
    }
}

/// The live session's floating island: where its turf is, and where things stand
/// on it. The cat keeps the left end, so nothing grows there. Plain arithmetic,
/// so it's tested without a screen.
public enum FloatingIsle {
    /// The drawing's own size, turf to tip.
    public static let width = 260.0
    public static let height = 150.0
    /// The turf, an ellipse across the top.
    public static let turf = (x: 130.0, y: 38.0, halfWidth: 120.0, halfHeight: 25.0)
    /// Where the cat's feet go.
    public static let feet = (x: 47.0, y: 42.0)
    /// The part of the turf left for plants.
    static let planted = 118.0...220.0

    /// The spots of one lift's own island, from the left: one row up to six, two
    /// rows past that, filled front row last.
    public static func spots(_ count: Int) -> [IsleSpot] {
        guard count > 0 else { return [] }
        if count <= 6 {
            let across: [Double] = switch count {
            case 1: [174]
            case 2: [156, 208]
            case 3: [142, 180, 216]
            default: [122, 143, 164, 185, 206, 227]
            }
            return across.prefix(count).enumerated().map { index, x in
                IsleSpot(x: x, y: index.isMultiple(of: 2) ? 40 : 48, scale: count > 3 ? 0.95 : 1.12)
            }
        }
        let back = (count + 1) / 2
        return row(of: back, y: 32, from: planted.lowerBound, scale: 0.75)
            + row(of: count - back, y: 49, from: planted.lowerBound + 8, scale: 0.75)
    }

    /// The spots of a small island shared by a block's lifts, a row each with the
    /// first at the back. Each row stands in the gaps of the one behind, so no
    /// plant hides another. `counts` is each lift's planned sets.
    public static func rows(_ counts: [Int]) -> [[IsleSpot]] {
        let step = counts.count > 1 ? min(16, 28 / Double(counts.count - 1)) : 0
        let back = turf.y - step * Double(counts.count - 1) / 2
        // How many gaps wide the widest row is, with the shift of the next one.
        let gaps = Double(max(1, (counts.max() ?? 1) - 1)) + (counts.count > 1 ? 0.5 : 0)
        let room = planted.upperBound - planted.lowerBound
        let gap = min(44, room / gaps)
        let left = planted.lowerBound + (room - gap * gaps) / 2
        return counts.enumerated().map { index, count in
            let shift = index.isMultiple(of: 2) ? 0 : gap / 2
            return (0..<max(0, count)).map { place in
                IsleSpot(
                    x: left + shift + gap * Double(place), y: back + step * Double(index),
                    scale: counts.count > 1 ? 0.75 : 0.84
                )
            }
        }
    }

    /// The spots of a whole workout on one island, one per lift in the workout's
    /// order: a single row up to four, two rows past that. The front row stands in
    /// the gaps of the back one, so no plant hides another.
    public static func workout(_ lifts: Int) -> [IsleSpot] {
        guard lifts > 0 else { return [] }
        let bed = 108.0...228.0
        let back = lifts <= 4 ? lifts : (lifts + 1) / 2
        let front = lifts - back
        // The turf curves away under the front row, so that one ends sooner.
        let gap = min(34, (bed.upperBound - bed.lowerBound) / Double(max(1, back - 1)),
                      (bed.upperBound - 8 - bed.lowerBound) / (Double(max(1, front)) - 0.5))
        let wide = max(Double(back - 1), front > 0 ? Double(front) - 0.5 : 0) * gap
        let left = bed.lowerBound + (bed.upperBound - bed.lowerBound - wide) / 2
        guard front > 0 else {
            return (0..<back).map { IsleSpot(x: left + gap * Double($0), y: $0.isMultiple(of: 2) ? 38 : 46, scale: 0.84) }
        }
        let scale = min(0.7, gap / 36)
        return (0..<back).map { IsleSpot(x: left + gap * Double($0), y: 30, scale: scale) }
            + (0..<front).map { IsleSpot(x: left + gap * (Double($0) + 0.5), y: 50, scale: scale) }
    }

    /// `count` spots at the same height, evenly apart but never far.
    private static func row(of count: Int, y: Double, from left: Double, scale: Double) -> [IsleSpot] {
        guard count > 0 else { return [] }
        let right = planted.upperBound
        let gap = count > 1 ? min(34, (right - left) / Double(count - 1)) : 0
        return (0..<count).map { IsleSpot(x: left + gap * Double($0), y: y, scale: scale) }
    }
}
