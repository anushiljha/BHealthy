import CoreEngine
import Foundation
import GRDB

/// What a database holds, in the few numbers a restore shows: the phone's
/// beside the backup's, so replacing one with the other is never a surprise.
public struct BackupContents: Sendable, Equatable {
    /// Finished sessions, not counting Recently deleted.
    public let sessions: Int
    public let lastSessionDay: Day?
    public let bodyWeights: Int
    public let runs: Int
    public let routines: Int
    /// The newest plan version's name, if a plan was imported.
    public let planName: String?
    /// In a backup, when it was made; on the phone, when the last backup
    /// left it.
    public let lastBackupAt: Date?
}

/// What decides whether an automatic copy is due
/// (docs/specs/automatic-backups.md).
public struct LogState: Sendable, Equatable {
    /// When the newest finished session, weigh-in, run or routine was saved, or a
    /// run last changed. Nil when there are none.
    public let newestEntry: Date?
    /// Finished sessions, not counting Recently deleted.
    public let sessions: Int
}

/// Why a file can't be restored. Nothing on the phone changes.
public enum BackupRefusal: Error, Sendable, Equatable {
    /// Not an SQLite file, or one that isn't BHealthy's.
    case notABackup
    /// BHealthy's, but SQLite finds it damaged.
    case damaged
    /// Made by a later version of BHealthy, with changes this one doesn't know.
    case needsNewerApp
}

/// A backup that passed every check and was brought up to date, waiting for
/// the hold to restore it.
public struct CheckedBackup: Sendable {
    let database: DatabaseQueue
    /// The working copy the checks ran on.
    public let url: URL
    public let contents: BackupContents

    /// Checks the backup at `url`, and migrates it forward when an older
    /// version of the app made it. The file is changed, so `url` must be the
    /// app's own working copy, never the picked file itself.
    public static func check(copyAt url: URL) throws -> CheckedBackup {
        let database: DatabaseQueue
        do {
            database = try DatabaseQueue(path: url.path)
            let applicationID = try database.read { db in
                try Int.fetchOne(db, sql: "PRAGMA application_id")
            }
            guard applicationID == AppDatabase.applicationID else { throw BackupRefusal.notABackup }
        } catch {
            throw BackupRefusal.notABackup
        }

        do {
            let isWhole = try database.read { db in
                try String.fetchOne(db, sql: "PRAGMA quick_check") == "ok"
            }
            guard isWhole else { throw BackupRefusal.damaged }
            if try database.read({ db in try AppDatabase.migrator.hasBeenSuperseded(db) }) {
                throw BackupRefusal.needsNewerApp
            }
            try AppDatabase.migrator.migrate(database)
            let contents = try database.read { db in
                // The restore copies pages, not rows, so no constraint is
                // checked on the way in: check the keys here instead.
                guard try Row.fetchOne(db, sql: "PRAGMA foreign_key_check") == nil else {
                    throw BackupRefusal.damaged
                }
                return try AppDatabase.contents(db)
            }
            return CheckedBackup(database: database, url: url, contents: contents)
        } catch let refusal as BackupRefusal {
            throw refusal
        } catch {
            throw BackupRefusal.damaged
        }
    }

    /// Closes the working copy and deletes it.
    public func discard() {
        try? database.close()
        try? FileManager.default.removeItem(at: url)
    }
}

extension AppDatabase {
    /// "BHLY", which migration 1 writes into the file's header.
    static let applicationID = 1_112_034_393

    /// Writes a copy of everything to `url`, marked as a backup made at
    /// `date`, ready for the share sheet. A file already at `url` is replaced.
    ///
    /// VACUUM INTO copies one consistent moment, even while a set is being
    /// written, into a single compact file in SQLite's ordinary journal mode,
    /// so it opens anywhere, pandas included. The phone's own date of the
    /// last backup changes only once the copy has left the phone
    /// (`recordBackup(at:)`).
    public func exportBackup(to url: URL, at date: Date) async throws {
        try? FileManager.default.removeItem(at: url)
        try await writer.vacuum(into: url.path)
        let copy = try DatabaseQueue(path: url.path)
        try await copy.write { db in
            try db.execute(sql: "UPDATE settings SET last_backup_at = ? WHERE id = 1", arguments: [date])
        }
        try copy.close()
    }

    /// Checks a copy `exportBackup` just made, before it's sent, and says what's
    /// in it. It's opened to read only, so the file that was checked is the file
    /// that goes.
    public static func contents(ofExportAt url: URL) async throws -> BackupContents {
        var configuration = Configuration()
        configuration.readonly = true
        do {
            let copy = try DatabaseQueue(path: url.path, configuration: configuration)
            let contents = try await copy.read { db in
                guard try Int.fetchOne(db, sql: "PRAGMA application_id") == applicationID,
                      try String.fetchOne(db, sql: "PRAGMA quick_check") == "ok",
                      try Row.fetchOne(db, sql: "PRAGMA foreign_key_check") == nil
                else { throw BackupRefusal.damaged }
                return try Self.contents(db)
            }
            try copy.close()
            return contents
        } catch {
            throw BackupRefusal.damaged
        }
    }

    /// The newest entry and the count of sessions, in one read.
    public func logState() async throws -> LogState {
        try await writer.read { db in
            guard let row = try Row.fetchOne(db, sql: """
                SELECT max(saved_at) AS newest, count(session_id) AS sessions FROM (
                    SELECT finished_at AS saved_at, id AS session_id FROM session
                        WHERE finished_at IS NOT NULL AND deleted_at IS NULL
                    UNION ALL
                    SELECT logged_at, NULL FROM body_weight
                    UNION ALL
                    SELECT saved_at, NULL FROM run
                    UNION ALL
                    SELECT saved_at, NULL FROM routine
                )
                """)
            else { return LogState(newestEntry: nil, sessions: 0) }
            return LogState(newestEntry: row["newest"], sessions: row["sessions"])
        }
    }

    /// Notes that a backup made at `date` left the phone.
    public func recordBackup(at date: Date) async throws {
        try await writer.write { db in
            try db.execute(sql: "UPDATE settings SET last_backup_at = ? WHERE id = 1", arguments: [date])
        }
    }

    /// What this phone holds, to set beside a backup's.
    public func contents() async throws -> BackupContents {
        try await writer.read { db in try Self.contents(db) }
    }

    /// Replaces everything on the phone with `backup`.
    ///
    /// SQLite's backup copies the file into this database page by page in a
    /// single write while the database stays open, so the screens keep their
    /// connection, and a failure part way leaves the phone as it was.
    public func restore(_ backup: CheckedBackup) async throws {
        let source = backup.database
        try await writer.writeWithoutTransaction { db in
            try source.read { sourceDB in try sourceDB.backup(to: db) }
        }
    }

    static func contents(_ db: Database) throws -> BackupContents {
        let counted = "FROM session WHERE finished_at IS NOT NULL AND deleted_at IS NULL"
        let lastDay = try String.fetchOne(db, sql: "SELECT max(day) \(counted)")
        return BackupContents(
            sessions: try Int.fetchOne(db, sql: "SELECT count(*) \(counted)") ?? 0,
            lastSessionDay: lastDay.flatMap(Day.init(isoText:)),
            bodyWeights: try Int.fetchOne(db, sql: "SELECT count(*) FROM body_weight") ?? 0,
            runs: try Int.fetchOne(db, sql: "SELECT count(*) FROM run") ?? 0,
            routines: try Int.fetchOne(db, sql: "SELECT count(*) FROM routine") ?? 0,
            planName: try String.fetchOne(db, sql: "SELECT name FROM plan_version ORDER BY id DESC LIMIT 1"),
            lastBackupAt: try settings(db).lastBackupAt
        )
    }
}
