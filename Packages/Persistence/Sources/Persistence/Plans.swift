import CoreEngine
import Foundation
import GRDB

/// A plan version as saved: the file's text as imported, and when.
public struct StoredPlan: Sendable, Equatable {
    public let id: Int64
    public let importedAt: Date
    /// The plan file in the program spec's JSON, as it was checked.
    public let document: String
    public let name: String
}

public enum PlanImportError: Error, Sendable, Equatable {
    /// A session is open, so the plan it runs on can't change under it.
    case sessionOpen
}

extension AppDatabase {
    /// The plan in use: the newest version imported, or nil before the first.
    public func currentPlan() async throws -> StoredPlan? {
        try await writer.read { db in try Self.currentPlan(db) }
    }

    /// Saves a checked plan as the newest version, all in one transaction, so
    /// a failure part way leaves the old plan as it was.
    ///
    /// Every exercise in the file is added, or updated where its id is
    /// already known, and marked as in this version. An exercise the new
    /// version drops keeps its row and its history; its older version number
    /// is how Train knows it's no longer in the plan. Settings that name a
    /// phase, gym or week type the new version lacks go back to the plan's
    /// own defaults, and a kept swap it no longer lists is dropped.
    ///
    /// A plan that came from the address by itself brings its `source`, saved
    /// in the same transaction, so the plan and what's known about it agree.
    @discardableResult
    public func importPlan(_ plan: CheckedPlan, at date: Date, from source: PlanSource? = nil) async throws -> StoredPlan {
        try await writer.write { db in
            let sessionOpen = try Bool.fetchOne(
                db, sql: "SELECT EXISTS (SELECT 1 FROM session WHERE finished_at IS NULL)"
            ) ?? false
            if sessionOpen {
                throw PlanImportError.sessionOpen
            }

            try db.execute(
                sql: "INSERT INTO plan_version (imported_at, document) VALUES (?, ?)",
                arguments: [date, plan.document]
            )
            let version = db.lastInsertedRowID

            for exercise in plan.program.exercises {
                try db.execute(
                    sql: """
                        INSERT INTO exercise (id, name, load, last_plan_version_id)
                        VALUES (?, ?, ?, ?)
                        ON CONFLICT (id) DO UPDATE SET
                            name = excluded.name,
                            load = excluded.load,
                            last_plan_version_id = excluded.last_plan_version_id
                        """,
                    arguments: [exercise.id, exercise.name, exercise.load.rawValue, version]
                )
            }

            try Self.resetSettings(db, for: plan.program)
            try Self.dropKeptSwaps(db, notIn: plan.program)
            if let source {
                try Self.setPlanSource(db, source)
            }

            guard let saved = try Self.currentPlan(db) else {
                preconditionFailure("The plan version just saved isn't there.")
            }
            return saved
        }
    }

    private static func resetSettings(_ db: Database, for program: Program) throws {
        guard let settings = try Row.fetchOne(
            db, sql: "SELECT phase, gym, picked_week_type FROM settings WHERE id = 1"
        ) else { return }

        if let phase: String = settings["phase"], program.phase(phase) == nil {
            try db.execute(sql: "UPDATE settings SET phase = NULL WHERE id = 1")
        }
        if let gym: String = settings["gym"], program.gym(gym) == nil {
            try db.execute(sql: "UPDATE settings SET gym = NULL, gym_day = NULL WHERE id = 1")
        }
        if let weekType: String = settings["picked_week_type"], program.weekType(weekType) == nil {
            try db.execute(sql: "UPDATE settings SET picked_week_type = NULL, picked_week_left = NULL WHERE id = 1")
        }
    }

    private static func currentPlan(_ db: Database) throws -> StoredPlan? {
        guard let row = try Row.fetchOne(db, sql: """
            SELECT id, imported_at, document, name
            FROM plan_version
            ORDER BY id DESC
            LIMIT 1
            """) else { return nil }
        return StoredPlan(
            id: row["id"],
            importedAt: row["imported_at"],
            document: row["document"],
            name: row["name"]
        )
    }
}
