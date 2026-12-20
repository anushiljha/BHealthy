import Testing
@testable import DesignTokens

struct IslandTests {
    @Test func lastTimesVolumeGivesTheMiddleWidth() {
        #expect(Island.width(volume: 1480, reference: 1480) == 42)
    }

    @Test func areaNotWidthCarriesTheRatio() {
        // Twice the work is √2 wider, so twice the area.
        let doubled = Island.width(volume: 2, reference: 1)
        #expect(doubled == 50)  // 59.4, kept to the most
        let slightlyMore = Island.width(volume: 1.21, reference: 1)
        #expect(abs(slightlyMore - 46.2) < 1e-9)
    }

    @Test func widthsStayBetweenThirtyAndFifty() {
        #expect(Island.width(volume: 1, reference: 100) == 30)
        #expect(Island.width(volume: 0, reference: 100) == 30)
        #expect(Island.width(volume: 1000, reference: 1) == 50)
    }

    @Test func withNothingToCompareTheIslandIsTheMiddleWidth() {
        #expect(Island.width(volume: 500, reference: 0) == 42)
    }

    @Test func isletsAreAHalfAndABitOfTheirOwnSize() {
        #expect(abs(Island.isletWidth(volume: 1, reference: 1) - 23.1) < 1e-9)
        #expect(Island.isletWidth(volume: 0.01, reference: 1) == 12)
    }

    @Test func theSameSeedDrawsTheSameOutline() {
        let seed = Island.seed(session: 42, block: 0, slot: 1, set: 2)
        let first = Island.outline(center: IslandPoint(100, 26), width: 42, seed: seed)
        let again = Island.outline(center: IslandPoint(100, 26), width: 42, seed: seed)
        #expect(first.start == again.start)
        #expect(first.pieces == again.pieces)
    }

    @Test func neighbouringSetsDrawDifferentOutlines() {
        let one = Island.outline(center: IslandPoint(0, 0), width: 42, seed: Island.seed(session: 7, block: 0, slot: 0, set: 1))
        let two = Island.outline(center: IslandPoint(0, 0), width: 42, seed: Island.seed(session: 7, block: 0, slot: 0, set: 2))
        #expect(one.pieces != two.pieces)
    }

    @Test func theOutlineClosesOnItsStartAndStaysNearTheEllipse() {
        let width = 42.0
        let outline = Island.outline(center: IslandPoint(0, 0), width: width, seed: 12_345)
        #expect(outline.pieces.count == 8)
        #expect(outline.pieces.last?.end == outline.start)
        for piece in outline.pieces {
            #expect(abs(piece.end.x) <= width / 2 * 1.08 + 1e-9)
            #expect(abs(piece.end.y) <= Island.halfHeight(width: width) * 1.08 + 1e-9)
        }
    }

    @Test func seedsStayInTheGeneratorsRange() {
        let seed = Island.seed(session: Int64.max, block: 9, slot: 9, set: 99, drop: 9)
        #expect((0..<233_280).contains(seed))
    }
}
