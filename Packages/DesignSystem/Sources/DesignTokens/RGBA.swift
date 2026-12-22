import Foundation

/// A color as red, green, blue and alpha, each from 0 to 1, in sRGB.
public struct RGBA: Sendable, Equatable {
    public let red: Double
    public let green: Double
    public let blue: Double
    public let alpha: Double

    public init(red: Double, green: Double, blue: Double, alpha: Double = 1) {
        self.red = red
        self.green = green
        self.blue = blue
        self.alpha = alpha
    }

    /// A color written as `0xRRGGBB`, as in the design tokens doc, with an
    /// optional alpha.
    public init(hex: UInt32, alpha: Double = 1) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            alpha: alpha
        )
    }

    /// This color laid over a background, the way the screen mixes a
    /// see-through color with what's under it.
    public func over(_ background: RGBA) -> RGBA {
        let a = alpha + background.alpha * (1 - alpha)
        guard a > 0 else { return RGBA(red: 0, green: 0, blue: 0, alpha: 0) }
        func mix(_ top: Double, _ bottom: Double) -> Double {
            (top * alpha + bottom * background.alpha * (1 - alpha)) / a
        }
        return RGBA(
            red: mix(red, background.red),
            green: mix(green, background.green),
            blue: mix(blue, background.blue),
            alpha: a
        )
    }

    /// A color part of the way from this one to another.
    public func mixed(with other: RGBA, by part: Double) -> RGBA {
        func mix(_ start: Double, _ end: Double) -> Double { start + (end - start) * part }
        return RGBA(
            red: mix(red, other.red), green: mix(green, other.green),
            blue: mix(blue, other.blue), alpha: mix(alpha, other.alpha)
        )
    }

    /// Relative luminance as WCAG 2 defines it: 0 for black, 1 for white.
    public var relativeLuminance: Double {
        func linear(_ channel: Double) -> Double {
            channel <= 0.04045 ? channel / 12.92 : pow((channel + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
    }

    /// The WCAG contrast ratio of a color drawn on a background, from 1 to 21.
    /// A see-through color is first laid over the background.
    public static func contrast(of foreground: RGBA, on background: RGBA) -> Double {
        let shown = foreground.alpha < 1 ? foreground.over(background) : foreground
        let a = shown.relativeLuminance
        let b = background.relativeLuminance
        return (max(a, b) + 0.05) / (min(a, b) + 0.05)
    }
}
