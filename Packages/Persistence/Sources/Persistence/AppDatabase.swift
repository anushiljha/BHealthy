import Foundation
import GRDB

/// The app's database: one SQLite file, changed only through numbered
/// migrations. Only this package talks to it.
public struct AppDatabase: Sendable {
    let writer: any DatabaseWriter

    /// Opens a database and runs any migrations it hasn't run yet.
    public init(_ writer: any DatabaseWriter) throws {
        self.writer = writer
        try Self.migrator.migrate(writer)
    }

    /// The app's own database file, in Application Support.
    public static func openAppFile() throws -> AppDatabase {
        let support = try FileManager.default.url(
            for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true
        )
        return try open(in: support.appendingPathComponent("Database", isDirectory: true))
    }

    /// The database file in `folder`, made if it isn't there yet.
    ///
    /// SQLite keeps two more files beside it while it runs, so the folder,
    /// not the file, carries the protection: everything made in it can be
    /// read once the phone has been unlocked after a restart, which a later
    /// Lock Screen timer needs.
    public static func open(in folder: URL) throws -> AppDatabase {
        let fileManager = FileManager.default
        try fileManager.createDirectory(at: folder, withIntermediateDirectories: true)
        #if os(iOS)
        try fileManager.setAttributes(
            [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication],
            ofItemAtPath: folder.path
        )
        #endif
        // A pool lets screens read while a set is being written.
        let pool = try DatabasePool(path: folder.appendingPathComponent("BHealthy.sqlite").path)
        return try AppDatabase(pool)
    }

    /// An empty database in memory, for tests and previews.
    public static func inMemory() throws -> AppDatabase {
        try AppDatabase(DatabaseQueue())
    }

    /// The migrations, in the order they run. Each runs once per database, and
    /// a migration that has shipped is never edited: a change is a new one.
    static var migrator: DatabaseMigrator {
        var migrator = DatabaseMigrator()
        migrator.registerMigration(Migration1.identifier) { db in
            try db.execute(sql: Migration1.sql)
        }
        migrator.registerMigration(Migration2.identifier) { db in
            try db.execute(sql: Migration2.sql)
        }
        migrator.registerMigration(Migration3.identifier) { db in
            try db.execute(sql: Migration3.sql)
        }
        migrator.registerMigration(Migration4.identifier) { db in
            try db.execute(sql: Migration4.sql)
        }
        migrator.registerMigration(Migration5.identifier) { db in
            try db.execute(sql: Migration5.sql)
        }
        migrator.registerMigration(Migration6.identifier) { db in
            try db.execute(sql: Migration6.sql)
        }
        migrator.registerMigration(Migration7.identifier) { db in
            try db.execute(sql: Migration7.sql)
        }
        migrator.registerMigration(Migration8.identifier) { db in
            try db.execute(sql: Migration8.sql)
        }
        return migrator
    }

    /// The migrations this database has run, in order.
    public func completedMigrations() throws -> [String] {
        try writer.read { db in try Self.migrator.completedMigrations(db) }
    }
}
