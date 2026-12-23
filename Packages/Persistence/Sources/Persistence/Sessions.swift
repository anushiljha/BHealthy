import CoreEngine
import Foundation
import GRDB

/// A session as saved: what the rules engine reads, plus where and when it ran.
public struct StoredSession: Sendable, Equatable {
    public let id: Int64
    public let gym: String
    public let startedAt: Date
    /// Nil while the session is open.
    public let finishedAt: Date?
    /// Whether it was typed in on a later day than it was done.
    public let isAddedLater: Bool
    public let logged: LoggedSession
}

extension AppDatabase {
    /// Every finished session not in Recently deleted, oldest first, the order
    /// the rules engine reads them in.
    public func finishedSessions() async throws -> [StoredSession] {
        try await writer.read { db in try Self.finishedSessions(db) }
    }

    /// The session started and not finished, if there is one.
    public func openSession() async throws -> StoredSession? {
        try await writer.read { db in try Self.openSession(db) }
    }

    /// Settles a session still open from before `midnight`, when today began: it's
    /// saved as finished at the time of its last set, on its own day, counting
    /// down a picked week as Finish does, or dropped when nothing was logged
    /// in it. Returns whether anything changed.
    ///
    /// It goes by when the session was started, not by its day, so one being added
    /// for an earlier day stays open while you type it in.
    @discardableResult
    public func settleOpenSession(startedBefore midnight: Date) async throws -> Bool {
        try await writer.write { db in
            guard let id = try Int64.fetchOne(
                db, sql: "SELECT id FROM session WHERE finished_at IS NULL AND started_at < ?",
                arguments: [midnight]
            ) else { return false }

            let lastSet = try String.fetchOne(db, sql: """
                SELECT max(logged_set.logged_at)
                FROM logged_set
                JOIN session_exercise ON session_exercise.id = logged_set.session_exercise_id
                WHERE session_exercise.session_id = ?
                """, arguments: [id])
            if let lastSet {
                try db.execute(sql: "UPDATE session SET finished_at = ? WHERE id = ?", arguments: [lastSet, id])
                try Self.countDownPickedWeek(db, after: id)
            } else {
                // Its exercises go with it (ON DELETE CASCADE).
                try db.execute(sql: "DELETE FROM session WHERE id = ?", arguments: [id])
            }
            return true
        }
    }

    static func finishedSessions(_ db: Database) throws -> [StoredSession] {
        try sessions(db, where: "session.finished_at IS NOT NULL AND session.deleted_at IS NULL")
    }

    static func openSession(_ db: Database) throws -> StoredSession? {
        try sessions(db, where: "session.finished_at IS NULL").first
    }

    /// The sessions `filter` picks, with their exercises, sets and drops: four
    /// queries in all, however many sessions there are.
    static func sessions(_ db: Database, where filter: String) throws -> [StoredSession] {
        let sessionRows = try Row.fetchAll(db, sql: """
            SELECT id, day, phase, rotation_workout, workout, gym, week_type, picked_week,
                   started_at, finished_at, added_later
            FROM session
            WHERE \(filter)
            ORDER BY day, started_at, id
            """)
        guard !sessionRows.isEmpty else { return [] }

        var drops: [Int64: [Drop]] = [:]
        for row in try Row.fetchAll(db, sql: """
            SELECT set_drop.set_id, set_drop.weight, set_drop.count
            FROM set_drop
            JOIN logged_set ON logged_set.id = set_drop.set_id
            JOIN session_exercise ON session_exercise.id = logged_set.session_exercise_id
            JOIN session ON session.id = session_exercise.session_id
            WHERE \(filter)
            ORDER BY set_drop.set_id, set_drop.number
            """) {
            drops[row["set_id"], default: []].append(Drop(weight: row["weight"], count: row["count"]))
        }

        var sets: [Int64: [LoggedSet]] = [:]
        for row in try Row.fetchAll(db, sql: """
            SELECT logged_set.id, logged_set.session_exercise_id, logged_set.weight,
                   logged_set.count, logged_set.rir
            FROM logged_set
            JOIN session_exercise ON session_exercise.id = logged_set.session_exercise_id
            JOIN session ON session.id = session_exercise.session_id
            WHERE \(filter)
            ORDER BY logged_set.session_exercise_id, logged_set.number
            """) {
            let id: Int64 = row["id"]
            sets[row["session_exercise_id"], default: []].append(LoggedSet(
                weight: row["weight"], count: row["count"], rir: row["rir"], drops: drops[id] ?? []
            ))
        }

        var exercises: [Int64: [LoggedExercise]] = [:]
        for row in try Row.fetchAll(db, sql: """
            SELECT session_exercise.id, session_exercise.session_id, session_exercise.exercise_id,
                   target_kind, target_low, target_high, target_single,
                   planned_sets_low, planned_sets_high, loaded_with, sets_skipped, block
            FROM session_exercise
            JOIN session ON session.id = session_exercise.session_id
            WHERE \(filter)
            ORDER BY session_exercise.session_id, session_exercise.block, session_exercise.slot
            """) {
            let id: Int64 = row["id"]
            exercises[row["session_id"], default: []].append(LoggedExercise(
                exercise: row["exercise_id"],
                target: try target(row),
                plannedSets: IntRange(row["planned_sets_low"], row["planned_sets_high"]),
                loadedWith: loadedWith(row),
                skippedSets: row["sets_skipped"],
                block: row["block"],
                sets: sets[id] ?? []
            ))
        }

        return try sessionRows.map { row in
            let id: Int64 = row["id"]
            let dayText: String = row["day"]
            guard let day = Day(isoText: dayText) else {
                throw DatabaseError(message: "Session \(id) has the day \(dayText), which isn't a date.")
            }
            let picked: Int = row["picked_week"]
            let addedLater: Int = row["added_later"]
            return StoredSession(
                id: id,
                gym: row["gym"],
                startedAt: row["started_at"],
                finishedAt: row["finished_at"],
                isAddedLater: addedLater == 1,
                logged: LoggedSession(
                    day: day,
                    phase: row["phase"],
                    rotationWorkout: row["rotation_workout"],
                    workout: row["workout"],
                    weekType: row["week_type"],
                    pickedWeek: picked == 1,
                    exercises: exercises[id] ?? []
                )
            )
        }
    }

    /// What a session row's weight was loaded with. The column's check allows only
    /// the three.
    static func loadedWith(_ row: Row) -> Exercise.LoadedWith? {
        let text: String? = row["loaded_with"]
        return text.flatMap(Exercise.LoadedWith.init(rawValue:))
    }

    /// The target copied into a session row; a one-number target keeps its
    /// own fail and top marks.
    static func target(_ row: Row) throws -> Target {
        let kindText: String = row["target_kind"]
        guard let kind = TargetKind(rawValue: kindText) else {
            throw DatabaseError(message: "A session exercise has the target kind \(kindText).")
        }
        let single: Int = row["target_single"]
        let low: Int = row["target_low"]
        let high: Int = row["target_high"]
        return Target(kind, single == 1 ? IntRange(low) : IntRange(low, high))
    }
}

extension Day {
    /// A day written as SQLite's date() writes it: 2026-12-19.
    init?(isoText text: String) {
        let parts = text.split(separator: "-")
        guard parts.count == 3,
              let year = Int(parts[0]), let month = Int(parts[1]), let day = Int(parts[2])
        else { return nil }
        self.init(year: year, month: month, day: day)
    }
}
