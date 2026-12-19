import Testing
@testable import DesignTokens

/// The Contrast table in docs/design-tokens.md, checked against the colors.
/// See-through colors are measured laid over `surface`, where they're used.
struct ContrastTests {
    struct Pair: Sendable, CustomTestStringConvertible {
        let foreground: ColorToken
        let background: ColorToken
        let light: Double
        let dark: Double
        /// Text needs 4.5 : 1; a shape that carries meaning needs 3 : 1.
        let isText: Bool

        var testDescription: String { "\(foreground) on \(background)" }

        func ratio(in appearance: Appearance) -> Double {
            let surface = ColorToken.surface.value(in: appearance)
            var back = background.value(in: appearance)
            if back.alpha < 1 { back = back.over(surface) }
            return RGBA.contrast(of: foreground.value(in: appearance), on: back)
        }
    }

    static let documented: [Pair] = [
        Pair(foreground: .ink, background: .page, light: 17.2, dark: 14.0, isText: true),
        Pair(foreground: .inkSoft, background: .page, light: 6.6, dark: 9.2, isText: true),
        Pair(foreground: .inkSoft, background: .field, light: 6.6, dark: 6.4, isText: true),
        Pair(foreground: .accentText, background: .surface, light: 6.4, dark: 9.7, isText: true),
        Pair(foreground: .warn, background: .page, light: 4.5, dark: 8.0, isText: true),
        Pair(foreground: .inkOnFill, background: .accent, light: 5.0, dark: 13.0, isText: true),
        Pair(foreground: .inkOnFill, background: .ink, light: 19.7, dark: 16.6, isText: true),
        Pair(foreground: .accentText, background: .accentSoft, light: 5.3, dark: 5.5, isText: true),
        Pair(foreground: .accent, background: .page, light: 4.4, dark: 10.9, isText: false),
        Pair(foreground: .accent, background: .accentWash, light: 4.4, dark: 6.9, isText: false),
        Pair(foreground: .track, background: .surface, light: 1.5, dark: 1.7, isText: false),
        Pair(foreground: .tickMajor, background: .surface, light: 2.4, dark: 3.4, isText: false),
    ]

    @Test("The colors give the ratios the doc lists", arguments: documented)
    func matchesTheDoc(_ pair: Pair) {
        #expect(abs(pair.ratio(in: .light) - pair.light) < 0.06)
        #expect(abs(pair.ratio(in: .dark) - pair.dark) < 0.06)
    }

    @Test("Every text pair passes WCAG AA in both modes", arguments: documented.filter(\.isText))
    func textPasses(_ pair: Pair) {
        for appearance in Appearance.allCases {
            #expect(pair.ratio(in: appearance) >= 4.5, "\(pair.testDescription), \(appearance)")
        }
    }

    /// `track` and the light `tickMajor` fall short on purpose: text beside
    /// them says the same thing. Every other shape must reach 3 : 1.
    @Test("Shapes that carry meaning reach 3 : 1, apart from the two allowed")
    func shapesPass() {
        let allowedShort: Set<String> = ["track light", "track dark", "tickMajor light"]
        for pair in Self.documented where !pair.isText {
            for appearance in Appearance.allCases {
                let key = "\(pair.foreground) \(appearance)"
                if allowedShort.contains(key) { continue }
                #expect(pair.ratio(in: appearance) >= 3, "\(key)")
            }
        }
    }

    @Test func laysSeeThroughColorsOverTheBackground() {
        let halfWhite = RGBA(hex: 0xFFFFFF, alpha: 0.5)
        let mixed = halfWhite.over(RGBA(hex: 0x000000))
        #expect(abs(mixed.red - 0.5) < 1e-9)
        #expect(mixed.alpha == 1)
    }

    @Test func blackOnWhiteIs21() {
        let ratio = RGBA.contrast(of: RGBA(hex: 0x000000), on: RGBA(hex: 0xFFFFFF))
        #expect(abs(ratio - 21) < 1e-9)
    }
}
