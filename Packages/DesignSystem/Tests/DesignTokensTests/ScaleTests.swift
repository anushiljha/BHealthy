import Testing
@testable import DesignTokens

struct ScaleTests {
    /// Text that can wrap, `headline` and below, gets at least Funnel's
    /// natural line so descenders never touch the next line.
    @Test("Wrapping sizes get at least the natural line height")
    func wrappingSizesBreathe() {
        let wrapping = TypeScale.all.filter { $0.token.size <= TypeScale.headline.size }
        #expect(wrapping.count == 7)
        for (name, token) in wrapping {
            #expect(token.lineHeight >= token.size * TypeToken.naturalLineRatio, "\(name)")
        }
    }

    @Test("Display sizes are Funnel Display at heavy; body and below are Funnel Sans")
    func facesSplitAtHeadline() {
        for (name, token) in TypeScale.all {
            if token.size >= TypeScale.headline.size {
                #expect(token.face == .display, "\(name)")
                #expect(token.fontName == "FunnelDisplay-ExtraBold", "\(name)")
            } else {
                #expect(token.face == .sans, "\(name)")
            }
        }
    }

    @Test("Every token draws with a bundled font")
    func everyFontIsBundled() {
        for (name, token) in TypeScale.all {
            #expect(TypeScale.fontNames.contains(token.fontName), "\(name)")
        }
        for weight in Weight.allCases {
            #expect(TypeScale.fontNames.contains(TypeScale.callout.weighted(weight).fontName))
        }
    }

    @Test func extraLineSpacingFillsTheGap() {
        #expect(TypeScale.caption.extraLineSpacing == 1)
        #expect(TypeScale.number.extraLineSpacing == 0)
    }

    @Test("Spacing sits on the 4-point grid, apart from the 2-point hairline")
    func spacingOnGrid() {
        for (name, points) in Space.all where name != "xxs" {
            #expect(points.truncatingRemainder(dividingBy: 4) == 0, "\(name)")
        }
        #expect(Space.all.map(\.points) == Space.all.map(\.points).sorted())
    }

    @Test("Buttons and their medallions fit the touch target")
    func buttonsFit() {
        #expect(Sizes.smallButton >= Sizes.touch)
        #expect(Sizes.buttonMedallion < Sizes.secondaryButton)
        #expect(Sizes.smallButtonMedallion < Sizes.smallButton)
    }
}
