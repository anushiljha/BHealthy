/// Where things go in the scene over the lift's card, for the room there is: the
/// lift's island in the middle, and two small ones in the sky. Points, from the
/// top left.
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

    /// A small island's button: the island and the words under it.
    public func button(_ place: Place) -> (x: Double, y: Double, width: Double, height: Double) {
        let origin = isleOrigin(place)
        return (
            origin.x - (Sizes.skyButton - Sizes.skyIsle) / 2, origin.y,
            Sizes.skyButton, skyLine - origin.y + Self.nameHeight
        )
    }

    /// Where the cat's feet go.
    public var feet: (x: Double, y: Double) {
        let origin = isleOrigin(.middle)
        let unit = isleWidth(.middle) / FloatingIsle.width
        return (origin.x + FloatingIsle.feet.x * unit, origin.y + FloatingIsle.feet.y * unit)
    }

    /// The top of the cat's ears.
    var catTop: Double {
        feet.y - Sizes.stageCat * scale * 1.05
    }

    /// Whether a small island has room there. The one on the left goes first,
    /// since the cat stands under it.
    public func hasRoom(for place: Place) -> Bool {
        switch place {
        case .middle: true
        case .next: height - Radius.sheet >= 200
        case .waiting: catTop >= skyLine + Self.nameHeight - Space.s
        }
    }
}
