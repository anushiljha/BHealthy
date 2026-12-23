import Testing
@testable import DesignTokens

/// The Train tab's tiles and trail (docs/specs/train.md).
struct TrainTests {
    // MARK: The tiles

    private func tile(_ steps: Int, width: Double = 176) -> ClimbTile {
        ClimbTile(steps: steps, width: width, height: Sizes.liftTile)
    }

    @Test func aLiftWithNothingGainedStandsOnLevelGround() {
        let level = tile(0)
        #expect(level.treads == [ClimbTile.Tread(left: 0, top: Sizes.liftTile - 14)])
        #expect(level.landingTop == Sizes.liftTile - 14)
    }

    @Test("Each step is a tread, up to a landing the weight fits on", arguments: 1...12)
    func stairsLeadToTheLanding(steps: Int) throws {
        let tile = tile(steps)
        #expect(tile.treads.count == min(steps, 10) + 1)
        #expect(tile.treads.first == ClimbTile.Tread(left: 0, top: Sizes.liftTile - 14))
        for (tread, next) in zip(tile.treads, tile.treads.dropFirst()) {
            #expect(next.left > tread.left)
            #expect(next.top < tread.top)
        }
        #expect(try #require(tile.treads.last).left == tile.width - ClimbTile.landing)

        let load = tile.load(size: Sizes.liftTileLoad)
        #expect(load.x - Sizes.liftTileLoad / 2 > tile.width - ClimbTile.landing)
        #expect(load.x + Sizes.liftTileLoad / 2 < tile.width)
        #expect(load.y - Sizes.liftTileLoad / 2 > 0)
        #expect(load.y + Sizes.liftTileLoad / 2 < tile.landingTop)
    }

    @Test func fourStepsReachTheFullHeight() {
        let tops = (0...12).map { tile($0).landingTop }
        for (lower, higher) in zip(tops.prefix(5), tops.dropFirst()).prefix(4) {
            #expect(higher < lower)
        }
        #expect(Set(tops.dropFirst(4)).count == 1)
        // Past ten the tile looks the same.
        #expect(tile(11) == tile(10))
    }

    @Test func aTileGrownForLargeTextKeepsItsShape() {
        let small = tile(3)
        let large = ClimbTile(steps: 3, width: 352, height: 2 * Sizes.liftTile, scale: 2)
        #expect(large.treads == small.treads.map { ClimbTile.Tread(left: 2 * $0.left, top: 2 * $0.top) })
        #expect(small.height - tile(10).landingTop == ClimbTile.stairs)
    }

    @Test("Text on the tiles reads in both modes", arguments: Appearance.allCases)
    func tileText(appearance: Appearance) {
        let pairs: [(ColorToken, ColorToken)] = [
            (.climbGain, .climbHill), (.onPaw, .paw), (.onIron, .iron), (.inkSoft, .page), (.inkSoft, .switchTrack),
        ]
        for (text, back) in pairs {
            let ratio = RGBA.contrast(of: text.value(in: appearance), on: back.value(in: appearance))
            #expect(ratio >= 4.5, "\(text) on \(back), \(appearance)")
        }
    }

    // MARK: The trail

    @Test func islandsWindLeftAndRight() {
        #expect((0..<4).map(Trail.inset) == [0, 58, 0, 58])
    }

    @Test("Dots run on from one row into the next, whatever their heights", arguments: 0..<4)
    func dotsMeet(index: Int) {
        let down = Trail.dots(index, isle: Sizes.trailIsle, height: 112, above: false)
        let up = Trail.dots(index + 1, isle: Sizes.trailIsle, height: 150, above: true)
        #expect(down.end == Trail.Place(x: Trail.inset(index) + Sizes.trailIsle / 2, y: 56))
        #expect(up.end == Trail.Place(x: Trail.inset(index + 1) + Sizes.trailIsle / 2, y: 75))
        #expect(down.start.y == 112)
        #expect(up.start.y == 0)
        #expect(down.start.x == up.start.x)
        // Both leave the edge toward their own island.
        #expect((down.control1.x - down.start.x) * (up.control1.x - up.start.x) < 0)
    }

    @Test("Every block has a place on the turf, clear of the cat", arguments: 1...10)
    func blocksFitTheIsland(blocks: Int) {
        for besideCat in [true, false] {
            let spots = Trail.spots(blocks, besideCat: besideCat)
            #expect(spots.count == blocks)
            for spot in spots {
                let away = (spot.x - FloatingIsle.turf.x) / FloatingIsle.turf.halfWidth
                #expect(abs(away) < 0.82)
            }
            for (spot, next) in zip(spots, spots.dropFirst()) {
                #expect(next.x - spot.x > 12)
            }
        }
        #expect(Trail.spots(blocks, besideCat: true).allSatisfy { $0.x > FloatingIsle.feet.x + 50 })
        #expect(Trail.spots(0, besideCat: true).isEmpty)
    }

    @Test("Text reads on every part of the trail's sky", arguments: Appearance.allCases)
    func skyText(appearance: Appearance) {
        let sky = SkyToken.morning.colors(in: appearance)
        for background in [sky.top, sky.middle, sky.low] {
            for text in [ColorToken.ink, .skySoft] {
                #expect(
                    RGBA.contrast(of: text.value(in: appearance), on: background) >= 4.5, "\(text), \(appearance)"
                )
            }
        }
        // The switch sits at the top of it.
        let track = ColorToken.switchTrackOnSky.value(in: appearance).over(sky.top)
        #expect(RGBA.contrast(of: ColorToken.inkSoft.value(in: appearance), on: track) >= 4.5)
    }
}
