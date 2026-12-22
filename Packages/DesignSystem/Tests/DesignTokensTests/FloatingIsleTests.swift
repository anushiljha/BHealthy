import Testing
@testable import DesignTokens

struct FloatingIsleTests {
    /// How far out on the turf a spot is: 0 in the middle, 1 on its edge.
    func reach(_ spot: IsleSpot) -> Double {
        let turf = FloatingIsle.turf
        let across = (spot.x - turf.x) / turf.halfWidth
        let down = (spot.y - turf.y) / turf.halfHeight
        return across * across + down * down
    }

    @Test("Every spot is on the turf and clear of the cat", arguments: 0...14)
    func spotsStayOnTheTurf(count: Int) {
        let spots = FloatingIsle.spots(count)
        #expect(spots.count == count)
        #expect(spots.allSatisfy { reach($0) < 1 && $0.x > FloatingIsle.feet.x + 40 })
        #expect(Set(spots.map { "\($0.x) \($0.y)" }).count == count)
    }

    @Test("A block's lifts share an island, a row each", arguments: [[3], [5], [3, 3], [2, 4], [6, 6], [3, 3, 3], [2, 2, 2, 2]])
    func rowsStayOnTheTurf(counts: [Int]) {
        let rows = FloatingIsle.rows(counts)
        #expect(rows.map(\.count) == counts)
        #expect(rows.joined().allSatisfy { reach($0) < 1 && $0.x > FloatingIsle.feet.x + 40 })
        // The back row is drawn first, so a later one stands in front.
        #expect(zip(rows, rows.dropFirst()).allSatisfy { back, front in back[0].y < front[0].y })
        // And in a gap, not right in front of what's behind it.
        for (back, front) in zip(rows, rows.dropFirst()) {
            #expect(front.allSatisfy { spot in back.allSatisfy { abs($0.x - spot.x) >= 9 } })
        }
    }

    @Test func aPairNeverGrowsTheSamePlant() {
        for lift in 0..<20 {
            #expect(Plant.forLift(lift) != Plant.forLift(lift + 1))
            #expect(Plant.forLift(lift) != .sprout)
        }
    }

    @Test("The list reads anywhere on its sky, in both modes", arguments: Appearance.allCases)
    func textOnTheListsSky(appearance: Appearance) {
        let sky = SkyToken.sunset.colors(in: appearance)
        for background in [sky.top, sky.middle, sky.low] {
            #expect(RGBA.contrast(of: sky.ink, on: background) >= 4.5)
            #expect(RGBA.contrast(of: ColorToken.skySoft.value(in: appearance), on: background) >= 4.5)
        }
    }
}
