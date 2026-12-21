import Testing
@testable import DesignTokens

struct SceneTests {
    static let skies = SkyToken.allCases.flatMap { sky in Appearance.allCases.map { (sky, $0) } }

    @Test("Text reads on every sky, in both modes", arguments: skies)
    func textOnTheSky(sky: SkyToken, appearance: Appearance) {
        let colors = sky.colors(in: appearance)
        // The words sit in the top half, above the low color.
        for background in [colors.top, colors.middle] {
            #expect(RGBA.contrast(of: colors.ink, on: background) >= 4.5)
        }
    }

    @Test("Text reads on every step", arguments: [GroundColors.day, .night])
    func textOnTheSteps(ground: GroundColors) {
        for step in [ground.reached, ground.waiting] {
            #expect(RGBA.contrast(of: step.ink, on: step.face) >= 4.5)
        }
        #expect(RGBA.contrast(of: ground.medallionInk, on: ground.medallion) >= 4.5)
    }

    @Test("Text reads on every section's tile, in both modes", arguments: Appearance.allCases)
    func textOnTheTiles(appearance: Appearance) {
        let pairs: [(ColorToken, ColorToken)] = [
            (.ink, .climbTile), (.climbInk, .climbTile), (.ink, .nudgeTile),
            (.ink, .weightTile), (.ink, .weightHill), (.ink, .sheet), (.inkSoft, .sheet),
        ]
        for (text, tile) in pairs {
            let ratio = RGBA.contrast(of: text.value(in: appearance), on: tile.value(in: appearance))
            #expect(ratio >= 4.5, "\(text) on \(tile), \(appearance)")
        }
        #expect(RGBA.contrast(of: ColorToken.weightLine.value(in: appearance), on: ColorToken.weightTile.value(in: appearance)) >= 3)
    }

    @Test func darkModeNeverLightsUpTheRoom() {
        for sky in SkyToken.allCases {
            #expect(sky.colors(in: .dark).isDark)
        }
        #expect(SkyToken.morning.colors(in: .dark) == SkyToken.night.colors(in: .light))
    }

    @Test func theSkyFollowsFixedHours() {
        #expect([4, 5, 16, 17, 20, 21, 0].map(SkyToken.at(hour:)) == [.night, .morning, .morning, .sunset, .sunset, .night, .night])
    }

    @Test("Steps climb inside the scene for every size of week", arguments: 1...6)
    func stepsFit(steps: Int) {
        let layout = StepLayout(steps: steps, width: 402)
        #expect(abs(layout.left(steps + 1) - 402) < 1e-9)
        for index in 1...steps {
            #expect(layout.top(index) < layout.top(index - 1))
            #expect(layout.left(index) < layout.left(index + 1))
        }
        #expect(layout.top(steps) >= StepLayout.fullPole)
        #expect(StepLayout(steps: steps, width: 402, isShort: true).height < layout.height)

        let spots = layout.flowerSpots(9)
        #expect(spots.count == 9)
        #expect(spots.allSatisfy { $0.x > 0 && $0.x < 402 })
        #expect(Set(spots.map { "\($0.x) \($0.y)" }).count == 9)
    }

    @Test func aStaircaseFillsItsTile() {
        #expect(Staircase.heights([100, 105, 110], top: 36, bottom: 64) == [64, 50, 36])
        #expect(Staircase.heights([40, 30], top: 36, bottom: 64, lowerIsBetter: true) == [64, 36])
        #expect(Staircase.heights([100, 100], top: 36, bottom: 64) == [64, 64])
    }
}
