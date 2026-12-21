import Testing
@testable import CoreEngine

struct BodyWeightTests {
    let start = day(2026, 1, 5)

    func entries(_ values: [(Int, Double)]) -> [WeighIn] {
        values.map { WeighIn(day: start.adding(days: $0.0), pounds: $0.1) }
    }

    @Test func theAverageIsTheLastSevenDays() throws {
        let trend = try #require(RulesEngine.bodyWeight(entries([(0, 190), (1, 180), (7, 184)]), today: start.adding(days: 7)))
        // Day 0 is 7 days back, so it's out.
        #expect(trend.average == 182)
        #expect(trend.line.map(\.pounds) == [190, 185, 182])
    }

    @Test func anOldEntryIsShownWithoutAnAverage() throws {
        let trend = try #require(RulesEngine.bodyWeight(entries([(0, 180)]), today: start.adding(days: 7)))
        #expect(trend.average == nil)
        #expect(trend.latest == WeighIn(day: start, pounds: 180))
        #expect(trend.line.count == 1)
    }

    @Test func theLineCoversEightWeeksAndNoEntriesIsNoTrend() throws {
        #expect(RulesEngine.bodyWeight([], today: start) == nil)
        let trend = try #require(RulesEngine.bodyWeight(entries([(0, 180), (3, 182)]), today: start.adding(days: 56)))
        // Day 0 has left the line but still counts in day 3's average.
        #expect(trend.line == [WeighIn(day: start.adding(days: 3), pounds: 181)])
    }
}
