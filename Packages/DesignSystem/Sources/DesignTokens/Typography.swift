/// The two faces of the Funnel family.
public enum Face: Sendable {
    /// Funnel Display: `headline` and every size above it.
    case display
    /// Funnel Sans, drawn for small text: `body` and every size below it.
    case sans
}

/// The three weights the app uses.
public enum Weight: Int, Sendable, CaseIterable {
    case semibold = 600
    case bold = 700
    case heavy = 800
}

/// The iOS text style a size scales with under Dynamic Type.
public enum TextStyleName: String, Sendable {
    case largeTitle, title, title2, title3, headline, subheadline, callout, footnote, caption, caption2
}

/// One size in the type scale: the Type table in docs/design-tokens.md.
public struct TypeToken: Sendable, Equatable {
    public let face: Face
    public let size: Double
    /// The line height in points, including the line's own height.
    public let lineHeight: Double
    public let weight: Weight
    public let scalesWith: TextStyleName
    /// Letter spacing as a fraction of the size (0.08 = 0.08 em).
    public let tracking: Double

    public init(
        face: Face, size: Double, lineHeight: Double, weight: Weight,
        scalesWith: TextStyleName, tracking: Double = 0
    ) {
        self.face = face
        self.size = size
        self.lineHeight = lineHeight
        self.weight = weight
        self.scalesWith = scalesWith
        self.tracking = tracking
    }

    /// The same size at another weight, for the tokens that allow two
    /// (`callout`, `footnote`). Funnel Display ships at heavy only.
    public func weighted(_ weight: Weight) -> TypeToken {
        TypeToken(
            face: face, size: size, lineHeight: lineHeight, weight: weight,
            scalesWith: scalesWith, tracking: tracking
        )
    }

    /// The PostScript name of the font file that draws this token.
    public var fontName: String {
        switch (face, weight) {
        case (.display, _): "FunnelDisplay-ExtraBold"
        case (.sans, .semibold): "FunnelSans-SemiBold"
        case (.sans, .bold): "FunnelSans-Bold"
        case (.sans, .heavy): "FunnelSans-ExtraBold"
        }
    }

    /// Both faces set a natural line of 1.25 × the size (ascender 1.0,
    /// descender 0.25).
    public static let naturalLineRatio = 1.25

    /// Space to add between lines to reach the token's line height. Display
    /// sizes set one line of digits and come out tighter than natural, so
    /// they add nothing.
    public var extraLineSpacing: Double {
        max(0, lineHeight - size * Self.naturalLineRatio)
    }
}

/// The type scale, largest first.
public enum TypeScale {
    /// The time left in a run's part, read from a treadmill away.
    public static let runTimer = TypeToken(face: .display, size: 88, lineHeight: 92, weight: .heavy, scalesWith: .largeTitle)
    public static let number = TypeToken(face: .display, size: 48, lineHeight: 52, weight: .heavy, scalesWith: .largeTitle)
    /// Home's headline: two lines at most.
    public static let display = TypeToken(face: .display, size: 30, lineHeight: 33, weight: .heavy, scalesWith: .title)
    public static let numberFraction = TypeToken(face: .display, size: 28, lineHeight: 30, weight: .heavy, scalesWith: .title)
    public static let numberTyping = TypeToken(face: .display, size: 40, lineHeight: 52, weight: .heavy, scalesWith: .largeTitle)
    public static let title = TypeToken(face: .display, size: 24, lineHeight: 28, weight: .heavy, scalesWith: .title2)
    public static let timer = TypeToken(face: .display, size: 21, lineHeight: 24, weight: .heavy, scalesWith: .title3)
    public static let headline = TypeToken(face: .display, size: 18, lineHeight: 23, weight: .heavy, scalesWith: .headline)
    public static let body = TypeToken(face: .sans, size: 15, lineHeight: 19, weight: .heavy, scalesWith: .subheadline)
    public static let callout = TypeToken(face: .sans, size: 14, lineHeight: 18, weight: .semibold, scalesWith: .callout)
    public static let footnote = TypeToken(face: .sans, size: 13, lineHeight: 17, weight: .semibold, scalesWith: .footnote)
    public static let caption = TypeToken(face: .sans, size: 12, lineHeight: 16, weight: .bold, scalesWith: .caption)
    public static let tag = TypeToken(face: .sans, size: 11, lineHeight: 14, weight: .heavy, scalesWith: .caption2, tracking: 0.08)
    public static let micro = TypeToken(face: .sans, size: 10, lineHeight: 13, weight: .bold, scalesWith: .caption2)

    /// Every token with its name, largest first.
    public static let all: [(name: String, token: TypeToken)] = [
        ("runTimer", runTimer), ("number", number), ("numberTyping", numberTyping), ("display", display), ("numberFraction", numberFraction),
        ("title", title), ("timer", timer), ("headline", headline), ("body", body),
        ("callout", callout), ("footnote", footnote), ("caption", caption), ("tag", tag), ("micro", micro),
    ]

    /// The font files the app bundles, by PostScript name.
    public static let fontNames = [
        "FunnelDisplay-ExtraBold", "FunnelSans-SemiBold", "FunnelSans-Bold", "FunnelSans-ExtraBold",
    ]
}
