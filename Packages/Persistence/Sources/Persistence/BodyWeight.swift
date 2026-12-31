import CoreEngine
import Foundation
import GRDB

/// One weigh-in. A day can have several.
public struct BodyWeightEntry: Sendable, Equatable, Identifiable {
    public let id: Int64
    public let day: Day
    public let pounds: Double
    public let loggedAt: Date
}

extension AppDatabase {
    /// Logs `pounds` for `day`, beside any the day already has.
    public func logBodyWeight(_ pounds: Double, on day: Day, at date: Date) async throws {
        try await writer.write { db in
            try db.execute(
                sql: "INSERT INTO body_weight (day, pounds, logged_at) VALUES (?, ?, ?)",
                arguments: [day.description, pounds, date]
            )
        }
    }

    /// Removes a weigh-in logged by mistake.
    public func removeBodyWeight(_ id: Int64) async throws {
        try await writer.write { db in
            try db.execute(sql: "DELETE FROM body_weight WHERE id = ?", arguments: [id])
        }
    }

    /// Every weigh-in, by day and then in the order they were logged. One a day for a
    /// year is 365 small rows.
    static func bodyWeights(_ db: Database) throws -> [BodyWeightEntry] {
        try Row.fetchAll(
            db, sql: "SELECT id, day, pounds, logged_at FROM body_weight ORDER BY day, logged_at, id"
        ).map { row in
            let dayText: String = row["day"]
            guard let day = Day(isoText: dayText) else {
                throw DatabaseError(message: "A body-weight entry has the day \(dayText), which isn't a date.")
            }
            return BodyWeightEntry(id: row["id"], day: day, pounds: row["pounds"], loggedAt: row["logged_at"])
        }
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
    /// Every weigh-in, by day and then in the order they were logged.
    public let bodyWeights: [BodyWeightEntry]
    /// Every finished walk-run, oldest first.
    public let runs: [StoredRun]
    /// The last home routine done, for Today.
    public let lastRoutine: StoredRoutine?

    /// The newest day's last weigh-in, which the ruler opens at.
    public var latestBodyWeight: BodyWeightEntry? { bodyWeights.last }

    /// The weigh-ins as the rules engine reads them.
    public var weighIns: [WeighIn] {
        bodyWeights.map { WeighIn(day: $0.day, pounds: $0.pounds) }
    }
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
                bodyWeights: try Self.bodyWeights(db),
                runs: try Self.runs(db),
                lastRoutine: try Self.lastRoutine(db)
            )
        }
    }
}
