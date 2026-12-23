/// One weigh-in, in pounds. A day can have several.
public struct WeighIn: Sendable, Equatable {
    public let day: Day
    public let pounds: Double

    public init(day: Day, pounds: Double) {
        self.day = day
        self.pounds = pounds
    }
}

/// Body weight as Home shows it: an average, so one salty dinner isn't news.
public struct BodyWeightTrend: Sendable, Equatable {
    /// The average of the last 7 days' entries, or nil without one.
    public let average: Double?
    /// The newest day's entry, shown with its date when there's no average.
    public let latest: WeighIn
    /// The same 7-day average on each day of the last 8 weeks that has an
    /// entry, oldest first.
    public let line: [WeighIn]
}

extension RulesEngine {
    public static let averageDays = 7

    /// The weigh-in that counts for each day: its first, from `entries` in the order
    /// they were logged within a day.
    ///
    /// Weight moves by a pound or more within a day, with food, water and sweat, so
    /// days only compare when each is weighed at the same point. The first is before
    /// the workout. Counting every one would let a day weighed twice pull the average.
    public static func daily(_ entries: [WeighIn]) -> [WeighIn] {
        var seen: Set<Day> = []
        return entries.filter { seen.insert($0.day).inserted }
    }

    /// The trend on `today` from `entries`, oldest first, with one counted for each
    /// day. Nil without any. The line needs entries from up to 62 days back.
    public static func bodyWeight(_ entries: [WeighIn], today: Day) -> BodyWeightTrend? {
        let past = daily(entries).filter { $0.day <= today }
        guard let latest = past.last else { return nil }

        func average(on day: Day) -> Double? {
            let near = past.filter { $0.day <= day && $0.day.days(until: day) < averageDays }
            return near.isEmpty ? nil : near.reduce(0) { $0 + $1.pounds } / Double(near.count)
        }
        let line = past
            .filter { $0.day.days(until: today) < liftWindowDays }
            .compactMap { entry in average(on: entry.day).map { WeighIn(day: entry.day, pounds: $0) } }
        return BodyWeightTrend(average: average(on: today), latest: latest, line: line)
    }
}
