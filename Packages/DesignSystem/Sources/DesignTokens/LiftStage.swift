/// Where things go in the scene over the lift's card, for the room there is: the
/// lift's island in the middle, two small ones in the sky, and the sun. Points,
/// from the top left.
public struct LiftStage: Sendable, Equatable {
    public enum Place: Sendable, Hashable, CaseIterable {
        /// The lift you're on.
        case middle
        /// The next lift, upper right.
        case next
        /// One left half done or put off, upper left.
        case waiting
    }

    public let width: Double
    public let height: Double

    /// `height` includes the part behind the card's rounded top.
    public init(width: Double, height: Double) {
        self.width = width
        self.height = max(0, height)
    }

    /// How much of its full size the middle island keeps.
    public var scale: Double {
        min(1, height / Sizes.stage)
    }

    /// An island's width at a place.
    public func isleWidth(_ place: Place) -> Double {
        place == .middle ? Sizes.stageIsle * scale : Sizes.skyIsle
    }

    /// An island's top left corner.
    public func isleOrigin(_ place: Place) -> (x: Double, y: Double) {
        let isle = isleWidth(place)
        let tall = isle * FloatingIsle.height / FloatingIsle.width
        return switch place {
        // The tip sits behind the card.
        case .middle: ((width - isle) / 2, height + Space.s - tall)
        case .next: (width - Space.m - isle, skyLine - tall)
        case .waiting: (Space.m, skyLine - tall)
        }
    }

    /// Where the small islands end and their names begin.
    private var skyLine: Double {
        max(84, min(128, height - Radius.sheet - 175, catTop - Self.nameHeight))
    }

    /// The room under a small island for its name and its line.
    static let nameHeight = 38.0

    /// A small island's button: the island and the words under it. It's wider than
    /// the island, and stops short of the screen's edge so a long name does too.
    public func button(_ place: Place) -> (x: Double, y: Double, width: Double, height: Double) {
        let origin = isleOrigin(place)
        let centered = origin.x - (Sizes.skyButton - Sizes.skyIsle) / 2
        return (
            max(Space.s, min(centered, width - Space.s - Sizes.skyButton)), origin.y,
            Sizes.skyButton, skyLine - origin.y + Self.nameHeight
        )
    }

    /// Where the cat's feet go.
    public var feet: (x: Double, y: Double) {
        let origin = isleOrigin(.middle)
        let unit = isleWidth(.middle) / FloatingIsle.width
        return (origin.x + FloatingIsle.feet.x * unit, origin.y + FloatingIsle.feet.y * unit)
    }

    /// The highest a plant on the middle island reaches, in the island's units over
    /// its top. What you tap there goes as high.
    public static let plantsRise = 40.0

    /// Where the sky over the plants ends.
    private var plantsTop: Double {
        isleOrigin(.middle).y - Self.plantsRise * isleWidth(.middle) / FloatingIsle.width
    }

    /// The sun's width with a rest running: the smaller one where the large one
    /// would come down onto the plants.
    public var sunWidth: Double {
        plantsTop >= Space.l + Sizes.sun ? Sizes.sun : Sizes.sunSmall
    }

    /// Whether the sun fits over the middle island.
    private var isSunCentered: Bool {
        plantsTop >= Space.l + sunWidth
    }

    /// The sun's middle: over the island, or at the upper right when the scene is
    /// too short for that. It stays there at rest, and grows around it. Its halo
    /// keeps clear of the dots along the top.
    public var sun: (x: Double, y: Double) {
        let top = min(Space.l, max(0, (height - Radius.sheet - sunWidth) / 2))
        return (isSunCentered ? width / 2 : width - Space.inset - sunWidth / 2, top + sunWidth / 2)
    }

    /// The top of the cat's ears.
    var catTop: Double {
        feet.y - Sizes.stageCat * scale * 1.05
    }

    /// Whether a small island has room there. The one on the left goes first,
    /// since the cat stands under it. Then the sun takes the next lift's place.
    public func hasRoom(for place: Place) -> Bool {
        switch place {
        case .middle: true
        case .next: isSunCentered
        case .waiting: catTop >= skyLine + Self.nameHeight - Space.s
        }
    }
}
