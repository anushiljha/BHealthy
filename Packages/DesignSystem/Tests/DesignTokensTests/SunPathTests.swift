import Testing
@testable import DesignTokens

@Suite("The sun during a run")
struct SunPathTests {
    @Test func itRisesOnTheLeftAndSetsOnTheRight() {
        let sun = [0, 0.25, 0.5, 0.75, 1].map { SunPath.sun(at: $0, width: 402, height: 300) }
        #expect(sun.map(\.x) == sun.map(\.x).sorted())
        #expect(sun[2].y < sun[1].y && sun[1].y < sun[0].y)
        #expect(abs(sun[0].y - sun[4].y) < 0.001)
        #expect(abs(sun[2].x - 201) < 0.001)
    }

    @Test(arguments: [104.0, 160, 250, 420], [320.0, 402, 440])
    func itStaysWholeAndClearOfTheCard(height: Double, width: Double) {
        let half = Sizes.sunResting / 2
        for step in -1...11 {
            let sun = SunPath.sun(at: Double(step) / 10, width: width, height: height)
            #expect(sun.x - half >= 0 && sun.x + half <= width)
            #expect(sun.y - half >= 0 && sun.y + half <= height - Radius.sheet + 0.001)
        }
    }
}
