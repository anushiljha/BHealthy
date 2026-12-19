import Testing
@testable import Persistence

struct AppDatabaseTests {
    @Test func aNewDatabaseOpens() throws {
        let database = try AppDatabase.inMemory()
        #expect(try database.completedMigrations() == [])
    }

    @Test func everyMigrationRunsOnOpen() throws {
        let database = try AppDatabase.inMemory()
        #expect(try database.completedMigrations() == AppDatabase.migrator.migrations)
    }
}
