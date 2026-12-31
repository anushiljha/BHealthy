import CoreEngine
import Foundation
import GRDB

/// A home routine as done.
public struct StoredRoutine: Sendable, Equatable, Identifiable {
    public let id: Int64
    public let day: Day
    public let moves: Int
    public let movesDone: Int

    public init(id: Int64, day: Day, moves: Int, movesDone: Int) {
        self.id = id
        self.day = day
        self.moves = moves
        self.movesDone = movesDone
    }
}

extension AppDatabase {
    /// Saves a routine and returns its id. It needs at least one move done.
    @discardableResult
    public func saveRoutine(
        on day: Day, moves: Int, done: Int, startedAt: Date, finishedAt: Date, at date: Date
    ) async throws -> Int64 {
        try await writer.write { db in
            try db.execute(
                sql: """
                    INSERT INTO routine (day, moves, moves_done, started_at, finished_at, saved_at)
                    VALUES (?, ?, ?, ?, ?, ?)
                    """,
                arguments: [day.description, moves, done, startedAt, finishedAt, date]
            )
            return db.lastInsertedRowID
        }
    }

    public func removeRoutine(_ id: Int64) async throws {
        try await writer.write { db in
            try db.execute(sql: "DELETE FROM routine WHERE id = ?", arguments: [id])
        }
    }

    /// The last one done. Nil before the first.
    static func lastRoutine(_ db: Database) throws -> StoredRoutine? {
        try Row.fetchOne(db, sql: """
            SELECT id, day, moves, moves_done FROM routine ORDER BY day DESC, started_at DESC, id DESC LIMIT 1
            """
        ).map { row in
            let dayText: String = row["day"]
            guard let day = Day(isoText: dayText) else {
                throw DatabaseError(message: "A routine has the day \(dayText), which isn't a date.")
            }
            return StoredRoutine(id: row["id"], day: day, moves: row["moves"], movesDone: row["moves_done"])
        }
    }
}
