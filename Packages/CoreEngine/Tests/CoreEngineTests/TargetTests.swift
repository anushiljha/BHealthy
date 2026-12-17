import Foundation
import Testing
@testable import CoreEngine

struct OneNumberCase: Sendable, CustomStringConvertible {
    let written: Int
    let failsBelow: Int
    let topFrom: Int

    var description: String { "\(written) reps" }
}

struct TargetTests {
    @Test(arguments: [
        OneNumberCase(written: 15, failsBelow: 12, topFrom: 13),
        OneNumberCase(written: 12, failsBelow: 10, topFrom: 11),
        OneNumberCase(written: 10, failsBelow: 8, topFrom: 9),
        OneNumberCase(written: 8, failsBelow: 7, topFrom: 7),
    ])
    func oneNumberTargetsUsePercentMarks(_ row: OneNumberCase) {
        let target = Target(.reps, IntRange(row.written))
        #expect(target.failsBelow == row.failsBelow)
        #expect(target.topFrom == row.topFrom)
        #expect(target.isFailed(row.failsBelow - 1))
        #expect(!target.isFailed(row.failsBelow))
        #expect(target.reachesTop(row.topFrom))
        #expect(!target.reachesTop(row.topFrom - 1))
    }

    @Test func aRangeFailsBelowItsBottomAndTopsOutAtItsTop() {
        let target = Target(.reps, IntRange(10, 12))
        #expect(target.isFailed(9))
        #expect(!target.isFailed(10))
        #expect(!target.reachesTop(11))
        #expect(target.reachesTop(12))
    }

    @Test func readsANumberOrAPair() throws {
        let decoder = JSONDecoder()
        let single = try decoder.decode(IntRange.self, from: Data("12".utf8))
        #expect(single == IntRange(12))
        #expect(single.isSingle)

        let pair = try decoder.decode(IntRange.self, from: Data("[10, 12]".utf8))
        #expect(pair == IntRange(10, 12))
        #expect(!pair.isSingle)

        #expect(throws: DecodingError.self) {
            try decoder.decode(IntRange.self, from: Data("[12, 10]".utf8))
        }
        #expect(throws: DecodingError.self) {
            try decoder.decode(IntRange.self, from: Data("[1, 2, 3]".utf8))
        }
    }

    @Test func capsBothEndsOfARange() {
        #expect(IntRange(3).capped(at: 2) == IntRange(2))
        #expect(IntRange(2, 3).capped(at: 2) == IntRange(2, 2))
        #expect(IntRange(4, 5).capped(at: 2) == IntRange(2, 2))
        #expect(IntRange(1, 2).capped(at: 3) == IntRange(1, 2))
    }
}
