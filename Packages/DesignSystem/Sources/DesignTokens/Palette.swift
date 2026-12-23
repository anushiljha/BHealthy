/// Light or dark mode.
public enum Appearance: Sendable, CaseIterable {
    case light
    case dark
}

/// Every color the app uses, by role. The values are the Color table in
/// docs/design-tokens.md; when one changes there, it changes here.
public enum ColorToken: String, Sendable, CaseIterable {
    case page
    case surface
    case control
    case field
    case fieldTyping
    /// A switch's track straight on the page, and on a sky.
    case switchTrack
    case switchTrackOnSky
    case track
    case tickMajor
    case tickMinor
    case ink
    case inkSoft
    case inkOnFill
    case accent
    case accentText
    case accentSoft
    case warn
    case overlayOnInk
    case ringOnInk
    case accentWash
    case sheet
    case climbTile
    case climbHill
    case climbInk
    /// The gain on a lift tile's landing, over `climbHill`.
    case climbGain
    case nudgeTile
    case weightTile
    case weightHill
    case weightLine
    case flag
    case pole
    // The live session's islands, and what's written on its sky.
    case turf
    case turfShine
    case turfLip
    case earth
    case earthShade
    case soil
    case stone
    case stoneShine
    case trail
    case skySoft
    /// The dot of a lift put off. Too faint for text on part of the sky.
    case dotLater
    // The sun as the rest timer: the ring that drains, and its words.
    case sunRing
    case onSun
    // The lift's card: the last set, what you load, and the reps.
    case strip
    case iron
    case onIron
    case ironSoft
    case onIronSoft
    case pin
    case paw
    case pawEmpty
    /// The count on a paw print.
    case onPaw

    public func value(in appearance: Appearance) -> RGBA {
        let (light, dark) = pair
        return appearance == .light ? light : dark
    }

    private var pair: (RGBA, RGBA) {
        switch self {
        case .page: (RGBA(hex: 0xEEF0F3), RGBA(hex: 0x262421))
        case .surface: (RGBA(hex: 0xFFFFFF), RGBA(hex: 0x302D29))
        case .control: (RGBA(hex: 0xFFFFFF), RGBA(hex: 0x36322E))
        case .field: (RGBA(hex: 0xEEF0F3), RGBA(hex: 0x423D38))
        case .switchTrack: (RGBA(hex: 0xE1E5EA), RGBA(hex: 0x423D38))
        case .switchTrackOnSky: (RGBA(hex: 0xFFFFFF, alpha: 0.42), RGBA(hex: 0x000000, alpha: 0.24))
        case .fieldTyping: (RGBA(hex: 0xE4F0DA), RGBA(hex: 0x3E4A2C))
        case .track: (RGBA(hex: 0xCBD1D8), RGBA(hex: 0x544D46))
        case .tickMajor: (RGBA(hex: 0xA3A9B1), RGBA(hex: 0x857D72))
        case .tickMinor: (RGBA(hex: 0xD3D8DE), RGBA(hex: 0x4E4842))
        case .ink: (RGBA(hex: 0x0B0B0C), RGBA(hex: 0xF7F3EC))
        case .inkSoft: (RGBA(hex: 0x4F555D), RGBA(hex: 0xCFC7BA))
        case .inkOnFill: (RGBA(hex: 0xFFFFFF), RGBA(hex: 0x16140F))
        case .accent: (RGBA(hex: 0x3F7D1F), RGBA(hex: 0xB8E86B))
        case .accentText: (RGBA(hex: 0x356B19), RGBA(hex: 0xB8E86B))
        case .accentSoft: (RGBA(hex: 0xE2EED8), RGBA(hex: 0xB8E86B, alpha: 0.22))
        case .warn: (RGBA(hex: 0xC2410C), RGBA(hex: 0xFFA574))
        case .overlayOnInk: (RGBA(hex: 0xFFFFFF, alpha: 0.12), RGBA(hex: 0x16140F, alpha: 0.10))
        case .ringOnInk: (RGBA(hex: 0xFFFFFF, alpha: 0.25), RGBA(hex: 0x16140F, alpha: 0.22))
        case .accentWash: (RGBA(hex: 0xEAF3E3), RGBA(hex: 0xB8E86B, alpha: 0.13))
        case .sheet: (RGBA(hex: 0xFFFFFF), RGBA(hex: 0x262421))
        case .climbTile: (RGBA(hex: 0xDDF3C8), RGBA(hex: 0x35452A))
        case .climbHill: (RGBA(hex: 0xA5DA78), RGBA(hex: 0x5A7F35))
        case .climbInk: (RGBA(hex: 0x2F6114), RGBA(hex: 0xC9F285))
        case .climbGain: (RGBA(hex: 0x2F6114), RGBA(hex: 0xFFFFFF))
        case .nudgeTile: (RGBA(hex: 0xFFDFBF), RGBA(hex: 0x5C3F2A))
        case .weightTile: (RGBA(hex: 0xCDECF6), RGBA(hex: 0x23474F))
        case .weightHill: (RGBA(hex: 0x93D0E4), RGBA(hex: 0x35697A))
        case .weightLine: (RGBA(hex: 0x1F6C86), RGBA(hex: 0xA9E0F0))
        case .flag: (RGBA(hex: 0xFF7A59), RGBA(hex: 0xFF7A59))
        case .pole: (RGBA(hex: 0x6B4B38), RGBA(hex: 0xF7F3EC))
        case .turf: (RGBA(hex: 0x97D163), RGBA(hex: 0x6E9A40))
        case .turfShine: (RGBA(hex: 0xB7E58B), RGBA(hex: 0x86B454))
        case .turfLip: (RGBA(hex: 0x5C9E33), RGBA(hex: 0x4A6E2A))
        case .earth: (RGBA(hex: 0x8C5A41), RGBA(hex: 0x5A463C))
        case .earthShade: (RGBA(hex: 0x6E4331), RGBA(hex: 0x43332B))
        case .soil: (RGBA(hex: 0x3C5A14, alpha: 0.3), RGBA(hex: 0x141E08, alpha: 0.4))
        case .stone: (RGBA(hex: 0x8F877B), RGBA(hex: 0x8F877B))
        case .stoneShine: (RGBA(hex: 0xBDB5A8), RGBA(hex: 0xBDB5A8))
        case .trail: (RGBA(hex: 0x501E00, alpha: 0.16), RGBA(hex: 0xFFFFFF, alpha: 0.13))
        case .skySoft: (RGBA(hex: 0x5B2E14), RGBA(hex: 0xE4EEE9))
        case .dotLater: (RGBA(hex: 0x9C3D0C), RGBA(hex: 0xFFB27F))
        case .sunRing: (RGBA(hex: 0xE8805A), RGBA(hex: 0xE8805A))
        case .onSun: (RGBA(hex: 0x2B1206), RGBA(hex: 0x2B1206))
        case .strip: (RGBA(hex: 0xFFF1DF), RGBA(hex: 0x1B1917))
        case .iron: (RGBA(hex: 0x3B3F49), RGBA(hex: 0x57504A))
        case .onIron: (RGBA(hex: 0xFFFFFF), RGBA(hex: 0xFFFFFF))
        case .ironSoft: (RGBA(hex: 0xA9AEB8), RGBA(hex: 0x3F3A35))
        case .onIronSoft: (RGBA(hex: 0x0B0B0C), RGBA(hex: 0xFFFFFF))
        case .pin: (RGBA(hex: 0xE8603C), RGBA(hex: 0xE8603C))
        case .paw: (RGBA(hex: 0xE07A2C), RGBA(hex: 0xFFAD66))
        case .pawEmpty: (RGBA(hex: 0xD5D9DF), RGBA(hex: 0x544D46))
        case .onPaw: (RGBA(hex: 0x2B1206), RGBA(hex: 0x2B1206))
        }
    }
}

/// The one shadow, `lift`, for things that float over the ribbon.
public struct ShadowToken: Sendable, Equatable {
    public let color: RGBA
    /// How far down the shadow falls, in points.
    public let offsetY: Double
    /// SwiftUI's shadow radius: about half a design tool's blur.
    public let radius: Double

    public static func lift(in appearance: Appearance) -> ShadowToken {
        switch appearance {
        case .light: ShadowToken(color: RGBA(hex: 0x141E28, alpha: 0.10), offsetY: 8, radius: 10)
        case .dark: ShadowToken(color: RGBA(hex: 0x000000, alpha: 0.38), offsetY: 8, radius: 10)
        }
    }
}
