import Foundation
import Testing
@testable import DesignTokens

struct LaunchClockTests {
    let start = Date(timeIntervalSince1970: 1_797_900_000)

    private func time(after gaps: [Double]) -> Double {
        var clock = LaunchClock(), date = start
        clock.advance(to: date)
        for gap in gaps {
            date += gap
            clock.advance(to: date)
        }
        return clock.time
    }

    @Test func itKeepsTimeAtAnySteadyRate() {
        for rate in [20.0, 60, 120] {
            #expect(abs(time(after: Array(repeating: 1 / rate, count: Int(rate))) - 1) < 1e-5)
        }
    }

    @Test func aStallIsAPauseNotASkip() {
        #expect(abs(time(after: [0.4, 0.9, 1 / 60]) - (0.1 + 1 / 60)) < 1e-5)
    }

    @Test func oneFrameAskedForTwiceCountsOnce() {
        #expect(time(after: [0, 0]) == 0)
        #expect(time(after: [-1]) == 0)
    }
}
