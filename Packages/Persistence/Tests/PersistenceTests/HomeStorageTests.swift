import CoreEngine
import Foundation
import GRDB
import Testing
@testable import Persistence

/// What Home adds: migration 2's two settings and the weigh-ins for its line.
struct HomeStorageTests {
    @Test func migrationTwoKeepsAVersionOneDatabaseAsItWas() throws {
        let queue = try DatabaseQueue()
        try AppDatabase.migrator.migrate(queue, upTo: Migration1.identifier)
        try queue.write { db in
            try db.execute(sql: """
                INSERT INTO plan_version (id, imported_at, document)
                    VALUES (1, '2026-12-18 14:00:00.000', '{"name": "Sample plan", "spec_version": "1.0"}');
                INSERT INTO exercise VALUES ('back-squat', 'Barbell back squat', 'total', 1);
                INSERT INTO session (id, plan_version_id, day, phase, rotation_workout, workout, gym,
                                     week_type, picked_week, started_at, finished_at)
                    VALUES (1, 1, '2026-12-14', 'full-body', 'a', 'a', 'main', 'normal', 0,
                            '2026-12-14 17:00:00.000', '2026-12-14 18:00:00.000');
                INSERT INTO session_exercise VALUES (10, 1, 0, 0, 'back-squat', 'reps', 6, 8, 0, 3, 3);
                INSERT INTO logged_set VALUES (100, 10, 1, 100, 8, NULL, 'Felt easy', '2026-12-14 17:10:00.000');
                INSERT INTO set_drop VALUES (100, 1, 80, 6);
                INSERT INTO body_weight VALUES ('2026-12-14', 180.5, '2026-12-14 12:00:00.000');
                INSERT INTO weight_step VALUES ('back-squat', 'main', 2.5);
                UPDATE settings SET phase = 'full-body', gym = 'main', gym_day = '2026-12-14',
                    picked_week_type = 'lighter', picked_week_left = 2,
                    last_backup_at = '2026-12-14 19:00:00.000';
                """)
        }
        let tables = [
            "plan_version", "exercise", "session", "session_exercise", "logged_set",
            "set_drop", "body_weight", "weight_step",
        ]
        let settingsV1 = """
            SELECT id, phase, gym, gym_day, picked_week_type, picked_week_left, last_backup_at FROM settings
            """
        // The columns it had then: later migrations add more.
        let selects = try queue.read { db in
            try tables.map { table in
                let columns = try db.columns(in: table).map(\.name).joined(separator: ", ")
                return "SELECT \(columns) FROM \(table)"
            }
        }
        func rows() throws -> [[Row]] {
            try queue.read { db in
                try selects.map { try Row.fetchAll(db, sql: $0) }
                    + [try Row.fetchAll(db, sql: settingsV1)]
            }
        }

        let before = try rows()
        #expect(before.allSatisfy { $0.count == 1 })
        let database = try AppDatabase(queue)
        #expect(try rows() == before)
        #expect(try database.completedMigrations() == ["v1", "v2", "v3", "v4", "v5", "v6", "v7", "v8"])
        let added = try queue.read { db in
            try Row.fetchOne(db, sql: "SELECT your_name IS NULL AND goal_weight IS NULL AS empty FROM settings")
        }
        let isEmpty: Bool = try #require(added)["empty"]
        #expect(isEmpty)
    }

    @Test func yourNameAndGoalAreSavedAndCleared() async throws {
        let database = try AppDatabase.inMemory()
        #expect(try await database.settings().yourName == nil)
        try await database.setYourName("  Sam ")
        try await database.setGoalWeight(175)
        #expect(try await database.settings().yourName == "Sam")
        #expect(try await database.settings().goalWeight == 175)

        try await database.setYourName(String(repeating: "a", count: 60))
        #expect(try await database.settings().yourName?.count == 40)
        try await database.setYourName("   ")
        try await database.setGoalWeight(nil)
        #expect(try await database.settings().yourName == nil)
        #expect(try await database.settings().goalWeight == nil)
    }

    @Test func aGoalAboveZeroOnly() async throws {
        let database = try AppDatabase.inMemory()
        await #expect(throws: DatabaseError.self) { try await database.setGoalWeight(0) }
    }

    @Test func theSnapshotHoldsEveryWeighInOldestFirst() async throws {
        let database = try AppDatabase.inMemory()
        for (offset, pounds) in [(3, 181.0), (0, 180.0), (1, 182.0)] {
            let day = Day(ordinal: 20_000 + offset)
            try await database.logBodyWeight(pounds, on: day, at: Date(timeIntervalSince1970: 0))
        }
        let snapshot = try await database.todaySnapshot()
        #expect(snapshot.weighIns.map(\.pounds) == [180, 182, 181])
    }
}
