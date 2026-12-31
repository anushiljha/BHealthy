import CoreEngine
import Foundation
import GRDB

/// A finished run as saved.
public struct StoredRun: Sendable, Equatable, Identifiable {
    public let id: Int64
    /// What the engine reads.
    public let logged: LoggedRun
    /// How long it took, without pauses.
    public let seconds: Int
    public let startedAt: Date
    public let finishedAt: Date

    public init(id: Int64, logged: LoggedRun, seconds: Int, startedAt: Date, finishedAt: Date) {
        self.id = id
        self.logged = logged
        self.seconds = seconds
        self.startedAt = startedAt
        self.finishedAt = finishedAt
    }
}

/// A run to save, just finished.
public struct FinishedRun: Sendable, Equatable {
    public let logged: LoggedRun
    public let seconds: Int
    public let startedAt: Date
    public let finishedAt: Date

    public init(logged: LoggedRun, seconds: Int, startedAt: Date, finishedAt: Date) {
        self.logged = logged
        self.seconds = seconds
        self.startedAt = startedAt
        self.finishedAt = finishedAt
    }
}

extension AppDatabase {
    /// Saves a finished run and returns its id.
    @discardableResult
    public func saveRun(_ run: FinishedRun, at date: Date) async throws -> Int64 {
        try await writer.write { db in
            let stage = run.logged.stage
            try db.execute(
                sql: """
                    INSERT INTO run (day, stage, rounds, jog_seconds, walk_seconds, jogged_seconds, seconds,
                                     feel, started_at, finished_at, saved_at)
                    VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                    """,
                arguments: [
                    run.logged.day.description, stage.id, stage.rounds, stage.jogSeconds, stage.walkSeconds,
                    run.logged.joggedSeconds, run.seconds, run.logged.feel?.rawValue,
                    run.startedAt, run.finishedAt, date,
                ]
            )
            return db.lastInsertedRowID
        }
    }

    /// Says how a run felt, right after it or the morning after.
    public func setFeel(_ feel: RunFeel, ofRun id: Int64, at date: Date) async throws {
        try await writer.write { db in
            try db.execute(
                sql: "UPDATE run SET feel = ?, saved_at = ? WHERE id = ?", arguments: [feel.rawValue, date, id]
            )
        }
    }

    public func removeRun(_ id: Int64) async throws {
        try await writer.write { db in
            try db.execute(sql: "DELETE FROM run WHERE id = ?", arguments: [id])
        }
    }

    /// Every run, oldest first, the order the engine reads them in. Three a week for
    /// a year is 156 small rows.
    static func runs(_ db: Database) throws -> [StoredRun] {
        try Row.fetchAll(db, sql: """
            SELECT id, day, stage, rounds, jog_seconds, walk_seconds, jogged_seconds, seconds,
                   feel, started_at, finished_at
            FROM run ORDER BY day, started_at, id
            """
        ).map { row in
            let dayText: String = row["day"]
            guard let day = Day(isoText: dayText) else {
                throw DatabaseError(message: "A run has the day \(dayText), which isn't a date.")
            }
            let feel: String? = row["feel"]
            return StoredRun(
                id: row["id"],
                logged: LoggedRun(
                    day: day,
                    stage: RunStage(
                        id: row["stage"], rounds: row["rounds"], jogSeconds: row["jog_seconds"],
                        walkSeconds: row["walk_seconds"]
                    ),
                    joggedSeconds: row["jogged_seconds"],
                    feel: feel.flatMap(RunFeel.init(rawValue:))
                ),
                seconds: row["seconds"],
                startedAt: row["started_at"],
                finishedAt: row["finished_at"]
            )
        }
    }
}
