/// The cat behind a page that's pulled down past its top
/// (docs/specs/easter-eggs.md): how much of her shows, and which way she leans.
public struct Peek: Sendable, Equatable {
    /// How far the page is pulled past its top, in points.
    public let pull: Double

    public init(pull: Double) {
        self.pull = max(0, pull)
    }

    /// Her drawing's height, at `Sizes.peekingCat` across.
    public static let height = Sizes.peekingCat * 110 / 140
    /// A small overscroll shows nothing.
    static let startsAt = 28.0
    static let speed = 1.2
    static let mostLean = 6.0

    /// How far she has come up over the page's edge.
    public var rise: Double {
        min(Self.height, max(0, (pull - Self.startsAt) * Self.speed))
    }

    /// Far enough up to have a nose to sniff with.
    public var isOut: Bool { rise >= Self.height * 0.6 }

    /// The corner of the page's top, which rounds off as it comes down.
    public var corner: Double { min(Radius.sheet, pull / 2) }

    /// Where her middle is across the page: beside the camera, not under it.
    public static func middle(of width: Double) -> Double { width * 0.7 }

    /// Which way the finger is from her, -1 for the left edge to 1 for the right.
    public static func side(of finger: Double, in width: Double) -> Double {
        guard width > 0 else { return 0 }
        return max(-1, min(1, (finger - middle(of: width)) / (width / 2)))
    }

    /// How far she leans toward it, in degrees.
    public static func lean(toward finger: Double, in width: Double) -> Double {
        side(of: finger, in: width) * mostLean
    }
}
