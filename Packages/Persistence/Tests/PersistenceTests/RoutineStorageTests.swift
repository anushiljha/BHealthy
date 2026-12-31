import CoreEngine
import Foundation
import GRDB
import Testing
@testable import Persistence

/// The home routine: migration 8, and saving and removing one.
struct RoutineStorageTests {
    let evening = Date(timeIntervalSince1970: 1_798_585_200)

    private func save(on date: Int, done: Int, in database: AppDatabase) async throws -> Int64 {
        try await database.saveRoutine(
            on: try #require(Day(year: 2026, month: 12, day: date)), moves: 5, done: done,
            startedAt: evening, finishedAt: evening + 480, at: evening + 480
        )
    }

    @Test func migrationEightKeepsAVersionSevenDatabaseAsItWas() throws {
        let queue = try DatabaseQueue()
        try AppDatabase.migrator.migrate(queue, upTo: Migration7.identifier)
        try queue.write { db in
            try db.execute(sql: """
                INSERT INTO body_weight VALUES (1, '2026-12-18', 180.5, '2026-12-18 12:00:00.000');
                INSERT INTO run VALUES (1, '2026-12-19', 'run-1', 5, 60, 150, 300, 1530, 'hard',
                    '2026-12-19 12:00:00.000', '2026-12-19 12:26:00.000', '2026-12-19 12:26:00.000');
                """)
        }
        func rows() throws -> [[Row]] {
            try queue.read { db in
                try ["body_weight", "run", "settings"].map { try Row.fetchAll(db, sql: "SELECT * FROM \($0)") }
            }
        }
        let before = try rows()
        #expect(before.allSatisfy { $0.count == 1 })
        _ = try AppDatabase(queue)
        #expect(try rows() == before)
        #expect(try queue.read { db in try Int.fetchOne(db, sql: "SELECT count(*) FROM routine") } == 0)
    }

    @Test func theLastOneIsTheLatestByDay() async throws {
        let database = try AppDatabase.inMemory()
        #expect(try await database.todaySnapshot().lastRoutine == nil)
        let latest = try await save(on: 29, done: 5, in: database)
        _ = try await save(on: 26, done: 3, in: database)

        let last = try #require(try await database.todaySnapshot().lastRoutine)
        #expect(last == StoredRoutine(id: latest, day: try #require(Day(year: 2026, month: 12, day: 29)), moves: 5, movesDone: 5))
        #expect(try await database.contents().routines == 2)
        #expect(try await database.logState() == LogState(newestEntry: evening + 480, sessions: 0))

        try await database.removeRoutine(latest)
        #expect(try await database.todaySnapshot().lastRoutine?.movesDone == 3)
    }

    @Test(arguments: [0, 6])
    func itNeedsAMoveDoneAndNoMoreThanItHas(done: Int) async throws {
        let database = try AppDatabase.inMemory()
        await #expect(throws: DatabaseError.self) { try await save(on: 29, done: done, in: database) }
    }
}
