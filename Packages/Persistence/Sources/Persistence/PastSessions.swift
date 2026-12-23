import CoreEngine
import Foundation
import GRDB

/// A finished session as the Train tab lists it.
public struct PastSession: Sendable, Equatable {
    public let id: Int64
    public let summary: SessionSummary
    /// When it went to Recently deleted, or nil if it's still in the history.
    public let deletedAt: Date?
}

/// What the Train tab reads beside the history Today already has, all from the
/// same moment.
public struct TrainSnapshot: Sendable {
    /// Newest first.
    public let sessions: [PastSession]
    /// Latest deleted first.
    public let recentlyDeleted: [PastSession]
    /// Exercises you've done that the plan in use lacks, as the last version to
    /// have them wrote them.
    public let droppedExercises: [Exercise]
}

/// A finished session opened again, to look over or fix, with what it was logged
/// by, all from the same moment.
public struct ReopenedSession: Sendable {
    public let live: LiveSession
    /// The plan it ran under, which a later one may have changed.
    public let program: Program
    /// Every session before it, oldest first: what its weights were suggested from.
    public let earlier: [LoggedSession]
    /// Your weight steps at its gym.
    public let weightSteps: [String: Double]
}

extension StoredSession {
    /// How long it ran, in whole minutes and at least one. Nil while it's open, and
    /// for one added later: that's how long the typing took.
    public var minutes: Int? { isAddedLater ? nil : Self.minutes(from: startedAt, to: finishedAt) }

    static func minutes(from start: Date, to finish: Date?) -> Int? {
        finish.map { max(1, Int(($0.timeIntervalSince(start) / 60).rounded())) }
    }
}

extension LiveSession {
    /// How long it ran, as `StoredSession` counts it.
    public var minutes: Int? { isAddedLater ? nil : StoredSession.minutes(from: startedAt, to: finishedAt) }
}

extension AppDatabase {
    /// How many days a session can be put back after it's deleted.
    public static let daysKeptAfterDeleting = 30

    /// Opens a finished session. One that's open, deleted or gone isn't found.
    public func reopenSession(_ id: Int64) async throws -> ReopenedSession {
        try await writer.read { db in
            let finished = try Self.finishedSessions(db)
            guard let index = finished.firstIndex(where: { $0.id == id }) else { throw SessionError.notFound }
            let live = try Self.liveSession(db, id: id)
            return ReopenedSession(
                live: live,
                program: try Self.program(db, version: live.planVersionID),
                earlier: finished[..<index].map(\.logged),
                weightSteps: try Self.weightSteps(db)[live.gym] ?? [:]
            )
        }
    }

    /// The plan as a version of it was imported.
    private static func program(_ db: Database, version: Int64) throws -> Program {
        let document = try String.fetchOne(
            db, sql: "SELECT document FROM plan_version WHERE id = ?", arguments: [version]
        )
        guard let document else {
            throw DatabaseError(message: "Plan version \(version) isn't there.")
        }
        return try Program.decode(from: Data(document.utf8))
    }

    public func trainSnapshot() async throws -> TrainSnapshot {
        try await writer.read { db in
            let kept = try Self.finishedSessions(db)
            let deleted = try Self.sessions(db, where: "session.deleted_at IS NOT NULL")

            var versions: [Int64: Int64] = [:]
            var deletedAt: [Int64: Date] = [:]
            for row in try Row.fetchAll(
                db, sql: "SELECT id, plan_version_id, deleted_at FROM session WHERE finished_at IS NOT NULL"
            ) {
                let id: Int64 = row["id"]
                let version: Int64 = row["plan_version_id"]
                let deleted: Date? = row["deleted_at"]
                versions[id] = version
                deletedAt[id] = deleted
            }

            // Many sessions share a plan version, so each is read once.
            var programs: [Int64: Program] = [:]
            func program(_ version: Int64) throws -> Program {
                if let program = programs[version] { return program }
                let program = try Self.program(db, version: version)
                programs[version] = program
                return program
            }

            func past(_ session: StoredSession) throws -> PastSession {
                guard let version = versions[session.id] else {
                    throw DatabaseError(message: "Session \(session.id) isn't finished.")
                }
                return PastSession(
                    id: session.id,
                    summary: try program(version).summary(
                        of: session.logged, gym: session.gym, minutes: session.minutes
                    ),
                    deletedAt: deletedAt[session.id]
                )
            }

            let dropped = try Row.fetchAll(db, sql: """
                SELECT id, last_plan_version_id
                FROM exercise
                WHERE last_plan_version_id < (SELECT max(id) FROM plan_version)
                    AND EXISTS (SELECT 1 FROM session_exercise WHERE exercise_id = exercise.id)
                ORDER BY id
                """).compactMap { row in
                let id: String = row["id"]
                let version: Int64 = row["last_plan_version_id"]
                return try program(version).exercise(id)
            }

            return TrainSnapshot(
                sessions: try kept.reversed().map(past),
                recentlyDeleted: try deleted.map(past)
                    .sorted { ($0.deletedAt ?? .distantPast) > ($1.deletedAt ?? .distantPast) },
                droppedExercises: dropped
            )
        }
    }

    /// Moves a finished session to Recently deleted, where it counts for nothing.
    public func deleteSession(_ id: Int64, at date: Date) async throws {
        try await writer.write { db in
            try db.execute(
                sql: """
                    UPDATE session SET deleted_at = ?
                    WHERE id = ? AND finished_at IS NOT NULL AND deleted_at IS NULL
                    """,
                arguments: [date, id]
            )
            guard db.changesCount > 0 else { throw SessionError.notFound }
        }
    }

    /// Puts a session back from Recently deleted, as it was.
    public func putBackSession(_ id: Int64) async throws {
        try await writer.write { db in
            try db.execute(
                sql: "UPDATE session SET deleted_at = NULL WHERE id = ? AND deleted_at IS NOT NULL", arguments: [id]
            )
            guard db.changesCount > 0 else { throw SessionError.notFound }
        }
    }

    /// Removes for good every session deleted 30 days or more before `date`.
    /// Its exercises, sets and drops go with it (ON DELETE CASCADE). Returns how
    /// many went.
    @discardableResult
    public func removeOldDeletedSessions(at date: Date) async throws -> Int {
        let cutoff = date.addingTimeInterval(-Double(Self.daysKeptAfterDeleting) * 24 * 60 * 60)
        return try await writer.write { db in
            try db.execute(sql: "DELETE FROM session WHERE deleted_at <= ?", arguments: [cutoff])
            return db.changesCount
        }
    }
}
