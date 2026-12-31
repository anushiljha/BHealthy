import Testing
@testable import Persistence

struct AppDatabaseTests {
    @Test func aNewDatabaseOpens() throws {
        let database = try AppDatabase.inMemory()
        #expect(try database.completedMigrations() == ["v1", "v2", "v3", "v4", "v5", "v6", "v7", "v8"])
    }

    @Test func everyMigrationRunsOnOpen() throws {
        let database = try AppDatabase.inMemory()
        #expect(try database.completedMigrations() == AppDatabase.migrator.migrations)
    }
}
