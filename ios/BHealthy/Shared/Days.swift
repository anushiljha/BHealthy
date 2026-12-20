import CoreEngine
import Foundation

extension Day {
    /// The calendar day `date` falls on in the phone's time zone. The engine
    /// only ever sees days, never clock times.
    static func on(_ date: Date, calendar: Calendar = .current) -> Day {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        guard let year = parts.year, let month = parts.month, let day = parts.day,
              let result = Day(year: year, month: month, day: day)
        else { preconditionFailure("The calendar gave a date that doesn't exist.") }
        return result
    }

    /// Midday on this day, for Foundation's formatters.
    var date: Date {
        let parts = DateComponents(year: year, month: month, day: day, hour: 12)
        return Calendar.current.date(from: parts) ?? .now
    }

    /// How a person says this day, seen from `today`: "today", "yesterday", a
    /// weekday within the last week, else "Dec 8".
    func spoken(from today: Day) -> String {
        switch days(until: today) {
        case 0: "today"
        case 1: "yesterday"
        case 2...6: date.formatted(.dateTime.weekday(.wide))
        default: date.formatted(.dateTime.month(.abbreviated).day())
        }
    }
}
