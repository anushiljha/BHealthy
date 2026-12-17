import Testing
@testable import CoreEngine

struct DayTests {
    @Test func countsFromJanuaryFirst1970() {
        #expect(day(1970, 1, 1).ordinal == 0)
        #expect(day(1969, 12, 31).ordinal == -1)
        #expect(day(2000, 2, 29).ordinal == 11_016)
        #expect(day(2026, 12, 17).ordinal == 20_804)
        #expect(day(1600, 3, 1).ordinal == -135_080)
    }

    @Test func turnsADayCountBackIntoTheSameDate() {
        for ordinal in stride(from: -800_000, through: 800_000, by: 997) {
            let date = Day(ordinal: ordinal)
            #expect(date.ordinal == ordinal)
            #expect(Day(year: date.year, month: date.month, day: date.day) == date)
        }
    }

    @Test func refusesDatesThatDontExist() {
        #expect(Day(year: 2026, month: 2, day: 29) == nil)
        #expect(Day(year: 1900, month: 2, day: 29) == nil)
        #expect(Day(year: 2026, month: 4, day: 31) == nil)
        #expect(Day(year: 2026, month: 13, day: 1) == nil)
        #expect(Day(year: 2026, month: 1, day: 0) == nil)
        #expect(Day(year: 2024, month: 2, day: 29) != nil)
        #expect(Day(year: 2000, month: 2, day: 29) != nil)
    }

    @Test func countsGapsAcrossMonthsAndYears() {
        #expect(day(2026, 1, 5).days(until: day(2026, 1, 12)) == 7)
        #expect(day(2026, 12, 28).days(until: day(2027, 1, 4)) == 7)
        #expect(day(2028, 2, 28).days(until: day(2028, 3, 1)) == 2)
        #expect(day(2026, 1, 12).days(until: day(2026, 1, 5)) == -7)
        #expect(day(2026, 12, 28).adding(days: 7) == day(2027, 1, 4))
    }

    @Test func ordersAndPrintsLikeADate() {
        #expect(day(2026, 1, 31) < day(2026, 2, 1))
        #expect(day(2025, 12, 31) < day(2026, 1, 1))
        #expect(day(2026, 1, 5).description == "2026-01-05")
    }
}
