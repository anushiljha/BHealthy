/// A lift's tile on the Train tab (docs/specs/train.md): a staircase across its
/// foot, a tread for each time the weight went up, and the landing at its end where
/// the weight stands. In points from the tile's top left. Plain arithmetic, so it's
/// tested without a screen.
public struct ClimbTile: Sendable, Equatable {
    /// One flat part of the staircase, up to where the next one starts.
    public struct Tread: Sendable, Equatable {
        public let left: Double
        public let top: Double
    }

    public let width: Double
    public let height: Double
    /// 1, or more on a tile grown for large text, where everything on it grows.
    public let scale: Double
    /// From the ground at the left. The last one is the landing, and level ground
    /// is all landing.
    public let treads: [Tread]

    /// More steps than this would be too narrow to tell apart.
    public static let mostSteps = 10
    /// The landing's width: the weight, with a little room either side.
    public static let landing = 78.0
    /// The most the stairs take of the tile's height, landing included: the ground
    /// under the first step, then as high as they get from the fourth on.
    public static let stairs = ground + fullRise
    static let ground = 14.0
    static let fullRise = 36.0
    /// Between the weight and the tile's edge, and under it.
    static let edge = 9.0
    static let gap = 2.0

    public init(steps: Int, width: Double, height: Double, scale: Double = 1) {
        self.width = width
        self.height = height
        self.scale = scale
        let steps = min(max(0, steps), Self.mostSteps)
        let rise = Self.rise(steps)
        treads = (0...steps).map { step in
            let share = steps == 0 ? 0 : Double(step) / Double(steps)
            return Tread(
                left: max(0, width - Self.landing * scale) * share,
                top: height - (Self.ground + rise * share) * scale
            )
        }
    }

    /// The top of the landing.
    public var landingTop: Double { treads[treads.count - 1].top }

    /// The middle of the weight standing on the landing, `size` across.
    public func load(size: Double) -> (x: Double, y: Double) {
        (width - Self.edge * scale - size / 2, landingTop - Self.gap - size / 2)
    }

    /// How far up `steps` lead: higher with each of the first four, so a lift just
    /// starting out doesn't look as far along as one that has climbed for months.
    static func rise(_ steps: Int) -> Double {
        steps == 0 ? 0 : min(fullRise, 7 + 8 * Double(steps))
    }
}
