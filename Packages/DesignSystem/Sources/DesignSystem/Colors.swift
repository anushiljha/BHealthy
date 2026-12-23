#if canImport(UIKit)
import DesignTokens
import SwiftUI
import UIKit

extension Color {
    /// A color token that follows light and dark mode.
    public init(token: ColorToken) {
        self.init(uiColor: UIColor { traits in
            let rgba = token.value(in: traits.userInterfaceStyle == .dark ? .dark : .light)
            return UIColor(red: rgba.red, green: rgba.green, blue: rgba.blue, alpha: rgba.alpha)
        })
    }
}

extension Color {
    /// A fixed color, for the scene's skies and steps, which pick their own
    /// light or dark version.
    public init(_ rgba: RGBA) {
        self.init(.sRGB, red: rgba.red, green: rgba.green, blue: rgba.blue, opacity: rgba.alpha)
    }
}

extension LinearGradient {
    /// A sky, from its top down to the ground.
    public init(_ sky: SkyColors) {
        self.init(
            stops: [
                .init(color: Color(sky.top), location: SkyColors.stops.top),
                .init(color: Color(sky.middle), location: SkyColors.stops.middle),
                .init(color: Color(sky.low), location: SkyColors.stops.low),
            ],
            startPoint: .top, endPoint: .bottom
        )
    }
}

extension ShapeStyle where Self == Color {
    public static var page: Color { Color(token: .page) }
    public static var surface: Color { Color(token: .surface) }
    public static var control: Color { Color(token: .control) }
    public static var field: Color { Color(token: .field) }
    public static var switchTrack: Color { Color(token: .switchTrack) }
    public static var switchTrackOnSky: Color { Color(token: .switchTrackOnSky) }
    public static var fieldTyping: Color { Color(token: .fieldTyping) }
    public static var track: Color { Color(token: .track) }
    public static var tickMajor: Color { Color(token: .tickMajor) }
    public static var tickMinor: Color { Color(token: .tickMinor) }
    public static var ink: Color { Color(token: .ink) }
    public static var inkSoft: Color { Color(token: .inkSoft) }
    public static var inkOnFill: Color { Color(token: .inkOnFill) }
    public static var accent: Color { Color(token: .accent) }
    public static var accentText: Color { Color(token: .accentText) }
    public static var accentSoft: Color { Color(token: .accentSoft) }
    public static var warn: Color { Color(token: .warn) }
    public static var overlayOnInk: Color { Color(token: .overlayOnInk) }
    public static var ringOnInk: Color { Color(token: .ringOnInk) }
    public static var accentWash: Color { Color(token: .accentWash) }
    public static var sheet: Color { Color(token: .sheet) }
    public static var climbTile: Color { Color(token: .climbTile) }
    public static var climbHill: Color { Color(token: .climbHill) }
    public static var climbInk: Color { Color(token: .climbInk) }
    public static var climbGain: Color { Color(token: .climbGain) }
    public static var nudgeTile: Color { Color(token: .nudgeTile) }
    public static var weightTile: Color { Color(token: .weightTile) }
    public static var weightHill: Color { Color(token: .weightHill) }
    public static var weightLine: Color { Color(token: .weightLine) }
    public static var flag: Color { Color(token: .flag) }
    public static var pole: Color { Color(token: .pole) }
    public static var turf: Color { Color(token: .turf) }
    public static var turfShine: Color { Color(token: .turfShine) }
    public static var turfLip: Color { Color(token: .turfLip) }
    public static var earth: Color { Color(token: .earth) }
    public static var earthShade: Color { Color(token: .earthShade) }
    public static var soil: Color { Color(token: .soil) }
    public static var stone: Color { Color(token: .stone) }
    public static var stoneShine: Color { Color(token: .stoneShine) }
    public static var trail: Color { Color(token: .trail) }
    public static var skySoft: Color { Color(token: .skySoft) }
    public static var dotLater: Color { Color(token: .dotLater) }
    public static var sunRing: Color { Color(token: .sunRing) }
    public static var onSun: Color { Color(token: .onSun) }
    public static var strip: Color { Color(token: .strip) }
    public static var iron: Color { Color(token: .iron) }
    public static var onIron: Color { Color(token: .onIron) }
    public static var ironSoft: Color { Color(token: .ironSoft) }
    public static var onIronSoft: Color { Color(token: .onIronSoft) }
    public static var pin: Color { Color(token: .pin) }
    public static var paw: Color { Color(token: .paw) }
    public static var pawEmpty: Color { Color(token: .pawEmpty) }
    public static var onPaw: Color { Color(token: .onPaw) }
}

extension View {
    /// The `lift` shadow, for things that float over the ribbon.
    public func lift() -> some View {
        modifier(LiftShadow())
    }
}

private struct LiftShadow: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        let shadow = ShadowToken.lift(in: colorScheme == .dark ? .dark : .light)
        let color = shadow.color
        return content.shadow(
            color: Color(red: color.red, green: color.green, blue: color.blue, opacity: color.alpha),
            radius: shadow.radius,
            y: shadow.offsetY
        )
    }
}
#endif
