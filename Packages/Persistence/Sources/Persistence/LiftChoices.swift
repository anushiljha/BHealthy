import CoreEngine
import GRDB

/// What you chose for a lift that outlives a session: plates or a pin at a gym,
/// and the swaps you kept.
extension AppDatabase {
    /// Plates or a pin where you picked one: by gym, then exercise.
    public func machineLoads() async throws -> [String: [String: Exercise.LoadedWith]] {
        try await writer.read { db in try Self.machineLoads(db) }
    }

    /// Picks what `exercise` loads with at `gym`, plates or a pin. The plan's own,
    /// or nil, removes the row, so a later change to the plan still applies.
    public func setMachineLoad(
        _ load: Exercise.LoadedWith?, planLoad: Exercise.LoadedWith, exercise: String, gym: String
    ) async throws {
        try await writer.write { db in
            if let load, load != planLoad {
                try db.execute(
                    sql: """
                        INSERT INTO machine_load (exercise_id, gym, loaded_with) VALUES (?, ?, ?)
                        ON CONFLICT (exercise_id, gym) DO UPDATE SET loaded_with = excluded.loaded_with
                        """,
                    arguments: [exercise, gym, load.rawValue]
                )
            } else {
                try db.execute(
                    sql: "DELETE FROM machine_load WHERE exercise_id = ? AND gym = ?", arguments: [exercise, gym]
                )
            }
        }
    }

    /// The swaps you kept, for `Program.applying(keptSwaps:gym:)`.
    public func keptSwaps() async throws -> [KeptSwap] {
        try await writer.read { db in try Self.keptSwaps(db) }
    }

    /// Keeps a swap from now on, in place of any kept before for that exercise.
    /// Keeping the plan's own exercise ends it.
    public func keepSwap(_ kept: KeptSwap) async throws {
        try await writer.write { db in
            if kept.swap == kept.exercise {
                try Self.deleteKeptSwap(db, kept)
            } else {
                try db.execute(
                    sql: """
                        INSERT INTO kept_swap (workout, gym, exercise_id, swap_id) VALUES (?, ?, ?, ?)
                        ON CONFLICT (workout, gym, exercise_id) DO UPDATE SET swap_id = excluded.swap_id
                        """,
                    arguments: [kept.workout, kept.gym, kept.exercise, kept.swap]
                )
            }
        }
    }

    static func machineLoads(_ db: Database) throws -> [String: [String: Exercise.LoadedWith]] {
        var loads: [String: [String: Exercise.LoadedWith]] = [:]
        for row in try Row.fetchAll(db, sql: "SELECT exercise_id, gym, loaded_with FROM machine_load") {
            loads[row["gym"], default: [:]][row["exercise_id"]] = loadedWith(row)
        }
        return loads
    }

    static func keptSwaps(_ db: Database) throws -> [KeptSwap] {
        try Row.fetchAll(db, sql: """
            SELECT workout, gym, exercise_id, swap_id FROM kept_swap ORDER BY workout, gym, exercise_id
            """).map { row in
            KeptSwap(workout: row["workout"], gym: row["gym"], exercise: row["exercise_id"], swap: row["swap_id"])
        }
    }

    /// Drops the kept swaps a new plan has no room for.
    static func dropKeptSwaps(_ db: Database, notIn program: Program) throws {
        for kept in try keptSwaps(db) where !program.allows(kept) {
            try deleteKeptSwap(db, kept)
        }
    }

    private static func deleteKeptSwap(_ db: Database, _ kept: KeptSwap) throws {
        try db.execute(
            sql: "DELETE FROM kept_swap WHERE workout = ? AND gym = ? AND exercise_id = ?",
            arguments: [kept.workout, kept.gym, kept.exercise]
        )
    }
}
