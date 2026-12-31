/// Home's five skies (docs/specs/home.md).
public enum SkyToken: String, Sendable, CaseIterable {
    case morning, sunset, night, rain, sunburst

    /// The clock's three. Rain and the sunburst are kept for their moments.
    public static func at(hour: Int) -> SkyToken {
        switch hour {
        case 5..<17: .morning
        case 17..<21: .sunset
        default: .night
        }
    }

    /// The sky's colors. In dark mode every sky is dark, and the clock's three
    /// share the night.
    public func colors(in appearance: Appearance) -> SkyColors {
        switch (self, appearance) {
        case (.morning, .light):
            SkyColors(top: 0x86D3F0, middle: 0xC9ECF0, low: 0xFFF1C4, sun: 0xFFD45C,
                      cloud: RGBA(hex: 0xFFFFFF), hillFar: 0xA6DDB4, hillNear: 0x86CC8C, isDark: false)
        case (.sunset, .light):
            SkyColors(top: 0xFF9E5E, middle: 0xFFC07A, low: 0xFFE7AE, sun: 0xFFF6D8,
                      cloud: RGBA(hex: 0xFFF6E4, alpha: 0.75), hillFar: 0xF79A68, hillNear: 0xE8805A, isDark: false)
        case (.rain, .light):
            SkyColors(top: 0x8FBBCB, middle: 0xB4D3DB, low: 0xDCEBEA, sun: 0xD5E8EE,
                      cloud: RGBA(hex: 0xF3FAFB), hillFar: 0x8DB7BE, hillNear: 0x76A6AE, isDark: false)
        case (.sunburst, .light):
            SkyColors(top: 0xFFC637, middle: 0xFFD968, low: 0xFFF1B8, sun: 0xFFF9E0,
                      cloud: RGBA(hex: 0xFFF9E0), hillFar: 0xFFB44A, hillNear: 0xF79C3C, isDark: false)
        case (.rain, .dark):
            SkyColors(top: 0x1C343D, middle: 0x2A4A55, low: 0x3E6670, sun: 0x3A5A65,
                      cloud: RGBA(hex: 0xD6E6EA, alpha: 0.16), hillFar: 0x2A4C55, hillNear: 0x223F48, isDark: true)
        case (.sunburst, .dark):
            SkyColors(top: 0x4A3310, middle: 0x6A4A16, low: 0x94691F, sun: 0xFFD98A,
                      cloud: RGBA(hex: 0xFFE9B8, alpha: 0.16), hillFar: 0x5E4318, hillNear: 0x4C3613, isDark: true)
        case (.night, _), (.morning, .dark), (.sunset, .dark):
            SkyColors(top: 0x12303B, middle: 0x1F4A50, low: 0x3C716A, sun: 0xFFF1C9,
                      cloud: RGBA(hex: 0xD6ECE6, alpha: 0.16), hillFar: 0x2B5A58, hillNear: 0x234D4D, isDark: true)
        }
    }
}

/// One sky: a gradient from top to low, what hangs in it, and the text on it.
public struct SkyColors: Sendable, Equatable {
    public let top: RGBA
    public let middle: RGBA
    public let low: RGBA
    /// The sun, or the moon.
    public let sun: RGBA
    /// Two soft rings around it, laid over each other.
    public let halo: RGBA
    public let cloud: RGBA
    public let hillFar: RGBA
    public let hillNear: RGBA
    /// A dark sky takes light text and the night's steps.
    public let isDark: Bool

    init(
        top: UInt32, middle: UInt32, low: UInt32, sun: UInt32, cloud: RGBA,
        hillFar: UInt32, hillNear: UInt32, isDark: Bool
    ) {
        self.top = RGBA(hex: top)
        self.middle = RGBA(hex: middle)
        self.low = RGBA(hex: low)
        self.sun = RGBA(hex: sun)
        self.halo = RGBA(hex: sun, alpha: isDark ? 0.08 : 0.3)
        self.cloud = cloud
        self.hillFar = RGBA(hex: hillFar)
        self.hillNear = RGBA(hex: hillNear)
        self.isDark = isDark
    }

    /// The greeting, headline and line.
    public var ink: RGBA { isDark ? RGBA(hex: 0xFBF6EA) : RGBA(hex: 0x0B0B0C) }
    /// The steps and the garden under this sky.
    public var ground: GroundColors { isDark ? .night : .day }

    /// Where each gradient color sits, from 0 at the top to 1 at the ground.
    public static let stops = (top: 0.0, middle: 0.42, low: 0.8)
}

/// The steps, reached and waiting, and what grows on them.
public struct GroundColors: Sendable, Equatable {
    public struct Step: Sendable, Equatable {
        /// The grass on top, the face under it, and the flecks on the face.
        public let grass: RGBA
        public let face: RGBA
        public let fleck: RGBA
        public let ink: RGBA
        public let flag: RGBA
    }

    public let reached: Step
    public let waiting: Step
    public let pole: RGBA
    /// A reached step's medallion and its letter.
    public let medallion: RGBA
    public let medallionInk: RGBA
    public let stem: RGBA

    public static let day = GroundColors(
        reached: Step(grass: RGBA(hex: 0x7FD043), face: RGBA(hex: 0x3F7D1F), fleck: RGBA(hex: 0x55982F),
                      ink: RGBA(hex: 0xFFFFFF), flag: FlowerColors.coral),
        waiting: Step(grass: RGBA(hex: 0xD3ECAE), face: RGBA(hex: 0xAFD787), fleck: RGBA(hex: 0xC0E19C),
                      ink: RGBA(hex: 0x24400F), flag: RGBA(hex: 0xFFFFFF)),
        pole: RGBA(hex: 0x6B4B38), medallion: RGBA(hex: 0xFFFFFF), medallionInk: RGBA(hex: 0x2F6114),
        stem: RGBA(hex: 0x2F6B14)
    )
    public static let night = GroundColors(
        reached: Step(grass: RGBA(hex: 0xB8E86B), face: RGBA(hex: 0x47752B), fleck: RGBA(hex: 0x5B8E38),
                      ink: RGBA(hex: 0xFFFFFF), flag: FlowerColors.coral),
        waiting: Step(grass: RGBA(hex: 0x5F9474), face: RGBA(hex: 0x33645A), fleck: RGBA(hex: 0x3F7468),
                      ink: RGBA(hex: 0xE4F3E2), flag: RGBA(hex: 0x7FA79B)),
        pole: RGBA(hex: 0xCDBBA0), medallion: RGBA(hex: 0xB8E86B), medallionInk: RGBA(hex: 0x16140F),
        stem: RGBA(hex: 0xB8E86B)
    )
}

/// The garden, and what shows in only one sky. The same in both modes.
public enum FlowerColors {
    /// Also a reached flag.
    public static let coral = RGBA(hex: 0xFF7A59)
    public static let white = RGBA(hex: 0xFFFFFF)
    public static let heart = RGBA(hex: 0xFFC93C)
    public static let gold = RGBA(hex: 0xFFC21A)
    public static let goldHeart = RGBA(hex: 0xB4610A)
    public static let star = RGBA(hex: 0xFFF1C9)
    public static let rain = RGBA(hex: 0xFFFFFF, alpha: 0.5)
    public static let ray = RGBA(hex: 0xFFF7D6, alpha: 0.6)
    public static let rayOnDark = RGBA(hex: 0xFFF7D6, alpha: 0.08)
    public static let confetti = [coral, RGBA(hex: 0x3F9A2B), RGBA(hex: 0x3BA7C9)]
}

/// Where everything stands in Home's scene, in points from the top left of the
/// steps' own area. Plain arithmetic, so it's tested without a screen.
public struct StepLayout: Sendable, Equatable {
    public struct Place: Sendable, Equatable {
        public let x: Double
        public let y: Double

        public init(x: Double, y: Double) {
            self.x = x
            self.y = y
        }
    }

    /// Steps above the ground: one per lift of a full week.
    public let steps: Int
    public let width: Double
    /// How far each step rises over the one before.
    public let rise: Double

    /// - Parameter isShort: half-height steps, for the accessibility text sizes.
    public init(steps: Int, width: Double, isShort: Bool = false) {
        precondition(steps > 0, "A week has at least one step.")
        self.steps = steps
        self.width = width
        let full = min(Self.highestRise, Self.climb / Double(steps))
        rise = isShort ? full / 2 : full
    }

    /// The whole climb, shared by the steps, and the most one of them takes.
    static let climb = 165.0
    static let highestRise = 55.0
    /// Room over the top step for its flag.
    static let headroom = 74.0
    /// The ground's depth down to the sheet, and what the sheet covers.
    public static let groundDepth = 36.0
    public static let underSheet = 32.0
    public static let groundWidth = 86.0

    public var height: Double {
        Self.headroom + rise * Double(steps) + Self.groundDepth + Self.underSheet
    }

    /// The top of step `index`; 0 is the ground.
    public func top(_ index: Int) -> Double {
        height - Self.underSheet - Self.groundDepth - rise * Double(index)
    }

    /// The left edge of step `index`; one past the last is the right edge.
    public func left(_ index: Int) -> Double {
        index == 0 ? 0 : Self.groundWidth + stepWidth * Double(index - 1)
    }

    public var stepWidth: Double { (width - Self.groundWidth) / Double(steps) }

    /// Where the cat's feet go: the middle of a step, and right of the flowers
    /// on the ground.
    public func feet(on index: Int) -> Place {
        let x = index == 0 ? 57 : left(index) + stepWidth / 2
        // The cat keeps its whiskers on the screen.
        return Place(x: min(x, width - 50), y: top(index) + 3)
    }

    /// Where the garden's flowers root, in the order they are planted: five on
    /// the ground, then two on each step's right edge, the lowest step first.
    public func flowerSpots(_ count: Int) -> [Place] {
        let ground = [13.0, 28, 43, 57, 72].map { Place(x: $0, y: top(0)) }
        var spots = ground
        var pair = 0
        while spots.count < count {
            let step = pair % steps + 1
            let inset = 8.0 + Double(pair / steps) * 28
            spots.append(Place(x: left(step + 1) - inset, y: top(step)))
            spots.append(Place(x: left(step + 1) - inset - 14, y: top(step)))
            pair += 1
        }
        return Array(spots.prefix(count))
    }

    /// How tall a flower stands: heights that keep neighbors from lining up, and
    /// a gold one over them all.
    public static func flowerHeight(_ index: Int, isGold: Bool) -> Double {
        isGold ? 44 : [22.0, 32, 20, 29, 19, 24, 18, 30, 21][index % 9]
    }

    /// The flower a tap at `touch` asks: the nearest one across, if the tap is
    /// about as high as it stands. They grow closer together than a fingertip.
    public func flower(at touch: Place, heights: [Double]) -> Int? {
        let near = zip(flowerSpots(heights.count), heights).enumerated().compactMap { index, flower -> (Int, Double)? in
            let (root, height) = flower
            let across = abs(touch.x - root.x)
            guard across <= Sizes.touch / 2, touch.y <= root.y + 12, touch.y >= root.y - height - 20 else { return nil }
            return (index, across)
        }
        return near.min { $0.1 < $1.1 }?.0
    }

    /// The top left corner of what a flower says, over its head and kept on the screen.
    public func note(over head: Place, width: Double, height: Double) -> Place {
        let most = max(Space.m, self.width - Space.m - width)
        return Place(x: min(max(head.x - width / 2, Space.m), most), y: head.y - height - Space.m)
    }

    /// A pole's height: the good week's stands tall enough to be seen past the
    /// cat, and the full week's fits under the headline.
    public static let goodPole = 116.0
    public static let fullPole = 64.0
}

/// A staircase of values, scaled into a tile. Home's lift tiles draw it.
public enum Staircase {
    /// Each value's height on the page, from `bottom` for the lowest to `top`
    /// for the highest. `lowerIsBetter` turns an assist machine's the right
    /// way up. Values that never change sit on the bottom.
    public static func heights(_ values: [Double], top: Double, bottom: Double, lowerIsBetter: Bool = false) -> [Double] {
        let shown = lowerIsBetter ? values.map { -$0 } : values
        guard let low = shown.min(), let high = shown.max(), high > low else {
            return shown.map { _ in bottom }
        }
        return shown.map { bottom - ($0 - low) / (high - low) * (bottom - top) }
    }
}
