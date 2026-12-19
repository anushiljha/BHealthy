import GRDB

/// The app's database: one SQLite file, changed only through numbered
/// migrations. Only this package talks to it.
public struct AppDatabase: Sendable {
    private let writer: any DatabaseWriter

    /// Opens a database and runs any migrations it hasn't run yet.
    public init(_ writer: any DatabaseWriter) throws {
        self.writer = writer
        try Self.migrator.migrate(writer)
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
        return migrator
    }

    /// The migrations this database has run, in order.
    public func completedMigrations() throws -> [String] {
        try writer.read { db in try Self.migrator.completedMigrations(db) }
    }
}
