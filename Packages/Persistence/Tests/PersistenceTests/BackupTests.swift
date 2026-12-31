import CoreEngine
import Foundation
import GRDB
import Testing
@testable import Persistence

/// Export, the checks a restore makes, and the restore itself, on real files.
struct BackupTests {
    let folder: URL
    let backupURL: URL
    let madeAt = Date(timeIntervalSince1970: 1_800_000_000)

    init() throws {
        folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("BackupTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        backupURL = folder.appendingPathComponent("BHealthy-backup.sqlite")
    }

    /// A database holding a plan named `plan`, finished sessions on `days`,
    /// and one body-weight entry.
    func filled(_ database: AppDatabase, plan: String, days: [String]) async throws {
        try await database.writer.write { db in
            try db.execute(sql: """
                INSERT INTO plan_version (id, imported_at, document)
                    VALUES (1, '2026-12-18 14:00:00.000', json_object('name', ?, 'spec_version', '1.0'));
                INSERT INTO exercise VALUES ('back-squat', 'Barbell back squat', 'total', 1);
                INSERT INTO body_weight (day, pounds, logged_at) VALUES ('2026-12-18', 170.5, '2026-12-18 08:00:00.000');
                """, arguments: [plan])
            for (index, day) in days.enumerated() {
                try db.execute(sql: """
                    INSERT INTO session (id, plan_version_id, day, phase, rotation_workout, workout, gym,
                                         week_type, picked_week, started_at, finished_at)
                    VALUES (?, 1, ?, 'full-body', 'a', 'a', 'main', 'normal', 0,
                            ? || ' 17:00:00.000', ? || ' 18:00:00.000');
                    INSERT INTO session_exercise VALUES (?, ?, 0, 0, 'back-squat', 'reps', 6, 8, 0, 3, 3, NULL, 0, 0);
                    INSERT INTO logged_set (session_exercise_id, number, weight, count, logged_at)
                        VALUES (?, 1, 100, 8, ? || ' 17:10:00.000');
                    """, arguments: [index + 1, day, day, day, index + 1, index + 1, index + 1, day])
            }
        }
    }

    func exported(plan: String = "Backup plan", days: [String]) async throws -> URL {
        let database = try AppDatabase.inMemory()
        try await filled(database, plan: plan, days: days)
        try await database.exportBackup(to: backupURL, at: madeAt)
        return backupURL
    }

    func refusal(for url: URL) -> BackupRefusal? {
        do {
            _ = try CheckedBackup.check(copyAt: url)
            return nil
        } catch {
            return error as? BackupRefusal
        }
    }

    // MARK: Export

    @Test func exportWritesOneOrdinaryFileMarkedAsBHealthys() async throws {
        let url = try await exported(days: ["2026-12-18"])
        let copy = try DatabaseQueue(path: url.path)
        let (applicationID, journalMode, sets) = try await copy.read { db in
            (
                try Int.fetchOne(db, sql: "PRAGMA application_id"),
                try String.fetchOne(db, sql: "PRAGMA journal_mode"),
                try Int.fetchOne(db, sql: "SELECT count(*) FROM logged_set")
            )
        }
        try copy.close()
        #expect(applicationID == AppDatabase.applicationID)
        #expect(journalMode == "delete")
        #expect(sets == 1)
        let leftovers = try FileManager.default.contentsOfDirectory(atPath: folder.path)
        #expect(leftovers == [url.lastPathComponent])
    }

    @Test func theCopyCarriesWhenItWasMadeAndThePhoneWaitsUntilItLeaves() async throws {
        let database = try AppDatabase.inMemory()
        try await filled(database, plan: "Plan", days: ["2026-12-18"])
        try await database.exportBackup(to: backupURL, at: madeAt)

        let checked = try CheckedBackup.check(copyAt: backupURL)
        #expect(checked.contents.lastBackupAt == madeAt)
        #expect(try await database.settings().lastBackupAt == nil)

        try await database.recordBackup(at: madeAt)
        #expect(try await database.settings().lastBackupAt == madeAt)
        checked.discard()
    }

    @Test func exportReplacesAnEarlierFileOfTheSameName() async throws {
        try Data("an older file".utf8).write(to: backupURL)
        let url = try await exported(days: ["2026-12-18"])
        #expect(refusal(for: url) == nil)
    }

    // MARK: Automatic copies

    @Test func aCopyMadeWhileASessionIsOpenIsWholeAndCountsTheFinishedOnes() async throws {
        let database = try AppDatabase.inMemory()
        try await filled(database, plan: "Plan", days: ["2026-12-14", "2026-12-16"])
        try await database.writer.write { db in
            try db.execute(sql: """
                INSERT INTO session (id, plan_version_id, day, phase, rotation_workout, workout, gym,
                                     week_type, picked_week, started_at)
                VALUES (9, 1, '2026-12-18', 'full-body', 'b', 'b', 'main', 'normal', 0, '2026-12-18 17:00:00.000');
                INSERT INTO session_exercise (id, session_id, block, slot, exercise_id, target_kind, target_low,
                                              target_high, target_single, planned_sets_low, planned_sets_high)
                    VALUES (9, 9, 0, 0, 'back-squat', 'reps', 6, 8, 0, 3, 3);
                INSERT INTO logged_set (session_exercise_id, number, weight, count, logged_at)
                    VALUES (9, 1, 105, 8, '2026-12-18 17:10:00.000');
                """)
        }
        try await database.exportBackup(to: backupURL, at: madeAt)
        let before = try Data(contentsOf: backupURL)

        let contents = try await AppDatabase.contents(ofExportAt: backupURL)
        #expect(contents.sessions == 2)
        #expect(contents.lastBackupAt == madeAt)
        #expect(try Data(contentsOf: backupURL) == before, "Checking a copy must not change it")
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path) == [backupURL.lastPathComponent])

        // The open session went along, and is still open.
        let checked = try CheckedBackup.check(copyAt: backupURL)
        let sets = try await checked.database.read { db in try Int.fetchOne(db, sql: "SELECT count(*) FROM logged_set") }
        #expect(sets == 3)
        checked.discard()
    }

    @Test func aCopyThatIsntWholeFailsItsCheck() async throws {
        let whole = try Data(contentsOf: try await exported(days: ["2026-12-18"]))

        try whole.prefix(whole.count / 2).write(to: backupURL)
        await #expect(throws: BackupRefusal.damaged) { try await AppDatabase.contents(ofExportAt: backupURL) }

        // The first page still opens; one further in is nonsense.
        var scrambled = whole
        scrambled.replaceSubrange(8_192..<12_288, with: Data(repeating: 0xA5, count: 4_096))
        try scrambled.write(to: backupURL)
        await #expect(throws: BackupRefusal.damaged) { try await AppDatabase.contents(ofExportAt: backupURL) }

        try Data("weight,reps\n100,8\n".utf8).write(to: backupURL)
        await #expect(throws: BackupRefusal.damaged) { try await AppDatabase.contents(ofExportAt: backupURL) }
    }

    @Test func theLogsStateIsItsNewestEntryAndItsFinishedSessions() async throws {
        let database = try AppDatabase.inMemory()
        #expect(try await database.logState() == LogState(newestEntry: nil, sessions: 0))

        // Two sessions, the later one finished after the only weigh-in.
        try await filled(database, plan: "Plan", days: ["2026-12-18", "2026-12-16"])
        func at(_ text: String) throws -> Date { try #require(ISO8601DateFormatter().date(from: text)) }
        #expect(try await database.logState() == LogState(newestEntry: at("2026-12-18T18:00:00Z"), sessions: 2))

        // Deleting one takes it out of both. An open session is in neither.
        try await database.deleteSession(1, at: madeAt)
        try await database.writer.write { db in
            try db.execute(sql: """
                INSERT INTO session (id, plan_version_id, day, phase, rotation_workout, workout, gym,
                                     week_type, picked_week, started_at)
                VALUES (9, 1, '2026-12-20', 'full-body', 'b', 'b', 'main', 'normal', 0, '2026-12-20 17:00:00.000');
                """)
        }
        #expect(try await database.logState() == LogState(newestEntry: at("2026-12-18T08:00:00Z"), sessions: 1))

        let weighed = try at("2026-12-21T07:30:00Z")
        try await database.logBodyWeight(171, on: try #require(Day(year: 2026, month: 12, day: 21)), at: weighed)
        #expect(try await database.logState() == LogState(newestEntry: weighed, sessions: 1))
    }

    // MARK: Contents

    @Test func contentsCountWhatTheAppCounts() async throws {
        let database = try AppDatabase.inMemory()
        try await filled(database, plan: "Plan", days: ["2026-12-14", "2026-12-18", "2026-12-16"])
        try await database.writer.write { db in
            // An open session and one in Recently deleted don't count.
            try db.execute(sql: """
                UPDATE session SET deleted_at = '2026-12-19 09:00:00.000' WHERE day = '2026-12-18';
                INSERT INTO session (id, plan_version_id, day, phase, rotation_workout, workout, gym,
                                     week_type, picked_week, started_at)
                VALUES (9, 1, '2026-12-20', 'full-body', 'b', 'b', 'main', 'normal', 0, '2026-12-20 17:00:00.000');
                """)
        }
        let contents = try await database.contents()
        #expect(contents == BackupContents(
            sessions: 2,
            lastSessionDay: Day(year: 2026, month: 12, day: 16),
            bodyWeights: 1,
            runs: 0,
            routines: 0,
            planName: "Plan",
            lastBackupAt: nil
        ))
    }

    @Test func anEmptyDatabaseHoldsNothing() async throws {
        let contents = try await AppDatabase.inMemory().contents()
        #expect(contents == BackupContents(sessions: 0, lastSessionDay: nil, bodyWeights: 0, runs: 0, routines: 0, planName: nil, lastBackupAt: nil))
    }

    // MARK: Checks

    @Test func aFileThatIsntSQLiteIsRefused() throws {
        try Data("weight,reps\n100,8\n".utf8).write(to: backupURL)
        #expect(refusal(for: backupURL) == .notABackup)
    }

    @Test func anEmptyFileIsRefused() throws {
        try Data().write(to: backupURL)
        #expect(refusal(for: backupURL) == .notABackup)
    }

    @Test func anotherAppsDatabaseIsRefused() throws {
        let other = try DatabaseQueue(path: backupURL.path)
        try other.write { db in try db.execute(sql: "CREATE TABLE note (text TEXT)") }
        try other.close()
        #expect(refusal(for: backupURL) == .notABackup)
    }

    @Test func aBackupFromANewerAppIsRefused() async throws {
        let url = try await exported(days: ["2026-12-18"])
        let copy = try DatabaseQueue(path: url.path)
        try await copy.write { db in
            try db.execute(sql: "INSERT INTO grdb_migrations VALUES ('v99')")
        }
        try copy.close()
        #expect(refusal(for: url) == .needsNewerApp)
    }

    @Test func aBackupWithBrokenKeysIsRefused() async throws {
        let url = try await exported(days: ["2026-12-18"])
        var config = Configuration()
        config.foreignKeysEnabled = false
        let copy = try DatabaseQueue(path: url.path, configuration: config)
        try await copy.write { db in
            try db.execute(sql: "DELETE FROM session_exercise")
        }
        try copy.close()
        #expect(refusal(for: url) == .damaged)
    }

    /// A file stamped as BHealthy's that never ran a migration stands in for
    /// a backup older than every migration since.
    @Test func anOlderBackupIsBroughtUpToDate() throws {
        let old = try DatabaseQueue(path: backupURL.path)
        try old.writeWithoutTransaction { db in
            try db.execute(sql: "PRAGMA application_id = \(AppDatabase.applicationID)")
        }
        try old.close()

        let checked = try CheckedBackup.check(copyAt: backupURL)
        let migrations = try checked.database.read { db in try AppDatabase.migrator.completedMigrations(db) }
        #expect(migrations == AppDatabase.migrator.migrations)
        #expect(checked.contents.sessions == 0)
        checked.discard()
    }

    @Test func discardDeletesTheWorkingCopy() async throws {
        let url = try await exported(days: ["2026-12-18"])
        let checked = try CheckedBackup.check(copyAt: url)
        checked.discard()
        #expect(!FileManager.default.fileExists(atPath: url.path))
    }

    // MARK: Restore

    @Test func restoreReplacesEverythingWhileThePhonesDatabaseStaysOpen() async throws {
        let phone = try AppDatabase.open(in: folder.appendingPathComponent("Phone", isDirectory: true))
        try await filled(phone, plan: "Phone plan", days: ["2026-12-20"])
        try await phone.logBodyWeight(171, on: try #require(Day(year: 2026, month: 12, day: 20)), at: madeAt)

        let url = try await exported(plan: "Backup plan", days: ["2026-12-14", "2026-12-16"])
        let checked = try CheckedBackup.check(copyAt: url)
        #expect(checked.contents.sessions == 2)

        try await phone.restore(checked)
        checked.discard()

        #expect(try await phone.contents() == BackupContents(
            sessions: 2,
            lastSessionDay: Day(year: 2026, month: 12, day: 16),
            bodyWeights: 1,
            runs: 0,
            routines: 0,
            planName: "Backup plan",
            lastBackupAt: madeAt
        ))
        #expect(try await phone.finishedSessions().map(\.logged.day.description) == ["2026-12-14", "2026-12-16"])
        #expect(try phone.completedMigrations() == AppDatabase.migrator.migrations)

        // The same connection writes on afterwards.
        try await phone.logBodyWeight(172, on: try #require(Day(year: 2026, month: 12, day: 21)), at: madeAt)
        #expect(try await phone.contents().bodyWeights == 2)
    }
}
