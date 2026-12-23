import CoreEngine
import Foundation
import GRDB

/// One day's body weight.
public struct BodyWeightEntry: Sendable, Equatable {
    public let day: Day
    public let pounds: Double
    public let loggedAt: Date
}

extension AppDatabase {
    /// The newest entry, which the ruler opens at.
    public func latestBodyWeight() async throws -> BodyWeightEntry? {
        try await writer.read { db in try Self.latestBodyWeight(db) }
    }

    /// Logs `pounds` for `day`. One entry per day: logging again replaces it.
    public func logBodyWeight(_ pounds: Double, on day: Day, at date: Date) async throws {
        try await writer.write { db in
            try db.execute(sql: """
                INSERT INTO body_weight (day, pounds, logged_at) VALUES (?, ?, ?)
                ON CONFLICT (day) DO UPDATE SET pounds = excluded.pounds, logged_at = excluded.logged_at
                """, arguments: [day.description, pounds, date])
        }
    }

    /// Every day's weight, oldest first. A year is 365 small rows.
    static func weighIns(_ db: Database) throws -> [WeighIn] {
        try Row.fetchAll(db, sql: "SELECT day, pounds FROM body_weight ORDER BY day").map { row in
            let dayText: String = row["day"]
            guard let day = Day(isoText: dayText) else {
                throw DatabaseError(message: "A body-weight entry has the day \(dayText), which isn't a date.")
            }
            return WeighIn(day: day, pounds: row["pounds"])
        }
    }

    static func latestBodyWeight(_ db: Database) throws -> BodyWeightEntry? {
        guard let row = try Row.fetchOne(
            db, sql: "SELECT day, pounds, logged_at FROM body_weight ORDER BY day DESC LIMIT 1"
        ) else { return nil }
        let dayText: String = row["day"]
        guard let day = Day(isoText: dayText) else {
            throw DatabaseError(message: "A body-weight entry has the day \(dayText), which isn't a date.")
        }
        return BodyWeightEntry(day: day, pounds: row["pounds"], loggedAt: row["logged_at"])
    }
}

/// Everything Home and Today read, in one read so the pieces agree with each other.
public struct TodaySnapshot: Sendable, Equatable {
    public let settings: AppSettings
    public let finished: [StoredSession]
    public let open: StoredSession?
    /// The open session with its order: which lifts wait, and when each set was logged.
    public let live: LiveSession?
    /// By gym, then exercise.
    public let weightSteps: [String: [String: Double]]
    /// Plates or a pin where you picked one: by gym, then exercise.
    public let machineLoads: [String: [String: Exercise.LoadedWith]]
    public let keptSwaps: [KeptSwap]
    public let latestBodyWeight: BodyWeightEntry?
    /// Every day's weight, oldest first.
    public let weighIns: [WeighIn]
}

extension AppDatabase {
    public func todaySnapshot() async throws -> TodaySnapshot {
        try await writer.read { db in
            let open = try Self.openSession(db)
            return TodaySnapshot(
                settings: try Self.settings(db),
                finished: try Self.finishedSessions(db),
                open: open,
                live: try open.map { try Self.liveSession(db, id: $0.id) },
                weightSteps: try Self.weightSteps(db),
                machineLoads: try Self.machineLoads(db),
                keptSwaps: try Self.keptSwaps(db),
                latestBodyWeight: try Self.latestBodyWeight(db),
                weighIns: try Self.weighIns(db)
            )
        }
    }
}
