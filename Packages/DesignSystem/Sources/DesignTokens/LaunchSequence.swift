import Foundation

/// The launch: the icon's circle turns into the cat's eye, the cat looks at
/// you, blinks, and hops back to where Home keeps it.
///
/// One clock drives all of it. Each frame is worked out from the time alone,
/// so a slow start skips frames without falling out of step, and every frame
/// can be tested without a screen.
public struct LaunchSequence: Sendable, Equatable {
    public struct Point: Sendable, Equatable {
        public let x: Double
        public let y: Double

        public init(x: Double, y: Double) {
            self.x = x
            self.y = y
        }
    }

    /// The cat as Home draws it.
    public struct Cat: Sendable, Equatable {
        /// The canvas's top left corner, in points on the screen.
        public let origin: Point
        /// Points for one of the art's units.
        public let scale: Double
        /// The canvas's height in units; the cat stands on its bottom edge.
        public let height: Double
        /// The middle of the eye on the left of the drawing, in units.
        public let eye: Point

        public init(origin: Point, scale: Double, height: Double, eye: Point) {
            self.origin = origin
            self.scale = scale
            self.height = height
            self.eye = eye
        }
    }

    /// When each part starts and ends, in seconds.
    enum Beat {
        /// The B squeezes into a slit, and the ring closes round it.
        static let squeeze = 0.28...0.44
        /// The green opens from the eye outward.
        static let open = 0.34...0.64
        /// The eye catches the light.
        static let light = 0.4...0.56
        /// The cat moves back until its whole face shows.
        static let back = 0.42...0.78
        /// Its pupils widen, as a cat's do for someone it likes.
        static let widen = 0.56...0.8
        static let blink = 0.82...0.98
        static let crouch = 0.94...1.02
        static let hop = 1.02...1.38
        static let land = 1.38...1.48
    }

    /// How long all of it takes, after the launch screen.
    public static let duration = Beat.land.upperBound
    /// With Reduce Motion the mark holds this long, then fades into Home.
    public static let stillHold = Beat.squeeze.lowerBound
    /// How long the mark waits for Home before it fades anyway.
    public static let patience = 2.0

    /// The mark's width on the launch screen, which the eye takes over.
    public static let mark = 116.0
    /// The width of the icon's ring, on the mark.
    public static let markRing = 116.0 * 40 / 660
    /// The icon's B sits a little right of the middle, and a little below it.
    public static let letterOffset = Point(x: 1.14, y: 2.63)
    /// An eye's radius and the rim round it, in the art's units.
    public static let eyeRadius = 9.4
    public static let eyeRim = 1.7
    /// From one eye to the other, in units.
    public static let eyeGap = 42.0
    /// Where the feet are across the canvas, and the head's width.
    static let feet = 70.0
    static let headWidth = 116.0
    /// How high the hop goes over a straight line.
    static let hopHeight = 140.0

    public let width: Double
    public let height: Double
    public let cat: Cat

    public init(width: Double, height: Double, cat: Cat) {
        self.width = width
        self.height = height
        self.cat = cat
    }

    /// The scale at which the eye is as wide as the mark.
    var nearScale: Double { Self.mark / (Self.eyeRadius * 2) }
    /// The scale at which the head nearly fills the screen's width.
    public var faceScale: Double { width * 0.84 / Self.headWidth }

    public func frame(at time: Double) -> LaunchFrame {
        let middle = Point(x: width / 2, y: height / 2)
        let near = nearScale, face = faceScale, far = cat.scale

        // Moving back: from the eye in the middle to the face in the middle.
        // The scale changes by equal ratios, which looks steady, and the
        // origin follows it, so every part of the cat moves in a straight line.
        var scale = near * pow(face / near, Self.ease(Beat.back, time))
        let nearOrigin = Point(x: middle.x - cat.eye.x * near, y: middle.y - cat.eye.y * near)
        let faceOrigin = Point(
            x: middle.x - (cat.eye.x + Self.eyeGap / 2) * face,
            y: middle.y - (cat.eye.y - 5) * face
        )
        let moved = (scale - near) / (face - near)
        var origin = Point(x: Self.mix(nearOrigin.x, faceOrigin.x, moved), y: Self.mix(nearOrigin.y, faceOrigin.y, moved))

        // The hop: the feet travel to Home's step along an arc.
        let hop = Self.ease(Beat.hop, time)
        if hop > 0 {
            scale = face * pow(far / face, hop)
            let shrunk = (scale - face) / (far - face)
            let start = Point(x: faceOrigin.x + Self.feet * face, y: faceOrigin.y + cat.height * face)
            let end = Point(x: cat.origin.x + Self.feet * far, y: cat.origin.y + cat.height * far)
            let lift = Self.hopHeight * hop * (1 - hop)
            origin = Point(
                x: Self.mix(start.x, end.x, shrunk) - Self.feet * scale,
                y: Self.mix(start.y, end.y, shrunk) - lift - cat.height * scale
            )
        }

        // Squash and stretch: a crouch, a stretch in the air, a soft landing.
        let crouch = Self.ease(Beat.crouch, time) * (1 - hop)
        let air = sin(.pi * hop)
        let landing = sin(.pi * Self.through(Beat.land, time))
        let squeeze = Self.ease(Beat.squeeze, time)
        let opened = Self.through(Beat.open, time)
        let shut = Self.middle(of: Beat.blink)
        let closing = Self.ease(Beat.blink.lowerBound...shut, time)
        let reopening = Self.ease(shut...Beat.blink.upperBound, time)

        return LaunchFrame(
            hole: opened < 1 ? Self.mix(Self.mark / 2 - 1, hypot(width, height) / 2 + 20, opened * opened) : nil,
            isCatShown: time >= Beat.open.lowerBound,
            scale: scale,
            origin: origin,
            wide: 1 + 0.05 * crouch - 0.06 * air + 0.09 * landing,
            tall: 1 - 0.07 * crouch + 0.1 * air - 0.13 * landing,
            lid: 1 - 0.92 * (closing - reopening),
            isWideAwake: time < shut,
            squeeze: squeeze,
            letterWidth: Self.mix(1, 0.06, squeeze),
            letterOpacity: 1 - Self.ease(0.38...0.44, time),
            light: Self.ease(Beat.light, time),
            pupil: Self.mix(1.1, 5.1, Self.ease(Beat.widen, time))
        )
    }

    /// How far through a beat the time is, from 0 to 1.
    private static func through(_ beat: ClosedRange<Double>, _ time: Double) -> Double {
        min(1, max(0, (time - beat.lowerBound) / (beat.upperBound - beat.lowerBound)))
    }

    /// The same, starting and ending gently.
    private static func ease(_ beat: ClosedRange<Double>, _ time: Double) -> Double {
        let part = through(beat, time)
        return part * part * (3 - 2 * part)
    }

    private static func middle(of beat: ClosedRange<Double>) -> Double {
        (beat.lowerBound + beat.upperBound) / 2
    }

    private static func mix(_ start: Double, _ end: Double, _ part: Double) -> Double {
        start + (end - start) * part
    }
}

/// One moment of the launch.
public struct LaunchFrame: Sendable, Equatable {
    /// The radius of the opening in the green; nil once the green is gone.
    public let hole: Double?
    /// Nothing but the mark shows until the green starts to open.
    public let isCatShown: Bool
    /// Points for one of the art's units, and where the canvas's corner is.
    public let scale: Double
    public let origin: LaunchSequence.Point
    /// Squash and stretch, from the feet up.
    public let wide: Double
    public let tall: Double
    /// How open the eyes are: 1 is open.
    public let lid: Double
    /// The launch draws the eyes until they shut in the blink; from then on
    /// they're the pose's own, so a sleeping cat goes back to sleep.
    public let isWideAwake: Bool
    /// From the mark (0) to an eye (1).
    public let squeeze: Double
    public let letterWidth: Double
    public let letterOpacity: Double
    /// The glints in the eyes: 1 is full size.
    public let light: Double
    /// Half the pupil's width, in units.
    public let pupil: Double

    /// A point of the art on the screen, before any squash.
    public func place(_ point: LaunchSequence.Point) -> LaunchSequence.Point {
        LaunchSequence.Point(x: origin.x + point.x * scale, y: origin.y + point.y * scale)
    }
}

/// The mark's colors and the cat's eyes. The same in both modes, since the
/// launch screen has the icon's green whatever the mode.
public enum LaunchColors {
    public static let ground = RGBA(hex: 0x3F7D1F)
    public static let disc = RGBA(hex: 0x568F3A)
    public static let ring = RGBA(hex: 0xFFFFFF)
    /// The third of the ring still to fill.
    public static let ringWaiting = RGBA(hex: 0x80AA6B)
    public static let letter = RGBA(hex: 0xFFFFFF)
    /// The eye's rim and pupil.
    public static let rim = RGBA(hex: 0x43332B)
    public static let iris = RGBA(hex: 0x7FC25B)
    public static let irisLight = RGBA(hex: 0xB4E07F)
    public static let glint = RGBA(hex: 0xFFFFFF)
}
