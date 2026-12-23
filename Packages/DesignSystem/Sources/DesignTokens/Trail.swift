/// The Train tab's trail of past sessions (docs/specs/train.md): islands that wind
/// left and right on their way down, with dots between them. A row's place is
/// counted within its month. Plain arithmetic, so it's tested without a screen.
public enum Trail {
    public struct Place: Sendable, Equatable {
        public let x: Double
        public let y: Double
    }

    /// Half of the way between two islands, as one curve.
    public struct Dots: Sendable, Equatable {
        /// Where the two rows meet. The dots are counted from here, so the last of
        /// one row and the first of the next are the same dot.
        public let start: Place
        public let control1: Place
        public let control2: Place
        /// The middle of the row's own island.
        public let end: Place
    }

    /// How far every other island stands to the right.
    public static let shift = 58.0

    /// The left edge of a row's island.
    public static func inset(_ index: Int) -> Double {
        index.isMultiple(of: 2) ? 0 : shift
    }

    /// The dots between a row's island and the one above or below it, in a row
    /// `height` high with an island `isle` wide in the middle of it.
    public static func dots(_ index: Int, isle: Double, height: Double, above: Bool) -> Dots {
        let here = inset(index) + isle / 2
        let there = inset(index + 1) + isle / 2
        // The first half of an S from one island's middle down to the next one's,
        // read from its far end.
        func place(_ x: Double, _ share: Double) -> Place {
            Place(x: x, y: height / 2 + (above ? -1 : 1) * height * share)
        }
        return Dots(
            start: place((here + there) / 2, 0.5),
            control1: place((3 * here + there) / 4, 0.39),
            control2: place(here, 0.275),
            end: place(here, 0)
        )
    }

    /// Where a session's blocks stand on its island, from the left, in the island's
    /// own units: across the whole of it, or clear of the cat on the newest one.
    public static func spots(_ blocks: Int, besideCat: Bool) -> [IsleSpot] {
        guard blocks > 0 else { return [] }
        let middle = besideCat ? 168.0 : 130
        let gap = blocks == 1 ? 0 : min(34, (besideCat ? 112.0 : 136) / Double(blocks - 1))
        let left = middle - gap * Double(blocks - 1) / 2
        return (0..<blocks).map { index in
            IsleSpot(x: left + gap * Double(index), y: index.isMultiple(of: 2) ? 38 : 46, scale: 0.84)
        }
    }
}
