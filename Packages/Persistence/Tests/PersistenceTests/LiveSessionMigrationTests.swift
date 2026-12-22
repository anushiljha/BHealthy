import GRDB
import Testing
@testable import Persistence

/// Migration 4, run on a copy of a version 3 database with a session in it.
struct LiveSessionMigrationTests {
    let queue: DatabaseQueue

    init() throws {
        queue = try DatabaseQueue()
        try AppDatabase.migrator.migrate(queue, upTo: "v3")
        try queue.write { db in
            try db.execute(sql: """
                INSERT INTO plan_version (id, imported_at, document)
                    VALUES (1, '2026-12-18 14:00:00.000', '{"name": "Sample plan", "spec_version": "1.0"}');
                INSERT INTO exercise VALUES ('back-squat', 'Barbell back squat', 'total', 1);
                INSERT INTO exercise VALUES ('goblet-squat', 'Goblet squat', 'total', 1);
                INSERT INTO weight_step VALUES ('back-squat', 'main', 5);
                """)
            try db.execute(
                sql: SchemaTests.sessionInsert,
                arguments: ["2026-12-18", "2026-12-18 14:00:00.000", "2026-12-18 15:00:00.000"]
            )
            try db.execute(sql: """
                INSERT INTO session_exercise (id, session_id, block, slot, exercise_id, target_kind,
                    target_low, target_high, target_single, planned_sets_low, planned_sets_high)
                    SELECT 1, id, 0, 0, 'back-squat', 'reps', 6, 10, 0, 2, 3 FROM session;
                INSERT INTO logged_set (session_exercise_id, number, weight, count, rir, logged_at)
                    VALUES (1, 1, 185, 8, 2, '2026-12-18 14:05:00.000');
                """)
        }
    }

    @Test func everyOlderRowIsUnchanged() throws {
        let selects = try queue.read { db in
            try ["plan_version", "exercise", "weight_step", "session", "session_exercise", "logged_set", "settings"]
                .map { table in
                    let columns = try db.columns(in: table).map(\.name).joined(separator: ", ")
                    return "SELECT \(columns) FROM \(table)"
                }
        }
        let before = try queue.read { db in try selects.map { try Row.fetchAll(db, sql: $0) } }
        #expect(before.allSatisfy { $0.count >= 1 })

        _ = try AppDatabase(queue)

        let after = try queue.read { db in try selects.map { try Row.fetchAll(db, sql: $0) } }
        #expect(after == before)
    }

    @Test func anOlderSlotStartsWithNothingSkipped() throws {
        _ = try AppDatabase(queue)
        let slot = try #require(try queue.read { db in
            try Row.fetchOne(db, sql: "SELECT loaded_with, sets_skipped, put_off FROM session_exercise")
        })
        let loadedWith: String? = slot["loaded_with"]
        let skipped: Int = slot["sets_skipped"]
        let putOff: Int = slot["put_off"]
        #expect(loadedWith == nil)
        #expect(skipped == 0)
        #expect(putOff == 0)
    }

    @Test(arguments: [
        "UPDATE session_exercise SET loaded_with = 'plates', sets_skipped = 2, put_off = 1",
        "INSERT INTO machine_load VALUES ('back-squat', 'main', 'plates')",
        "INSERT INTO kept_swap VALUES ('workout-a', 'main', 'back-squat', 'goblet-squat')",
    ])
    func allowed(sql: String) throws {
        _ = try AppDatabase(queue)
        try queue.write { db in try db.execute(sql: sql) }
    }

    @Test(arguments: [
        "UPDATE session_exercise SET loaded_with = 'barbell'",
        "UPDATE session_exercise SET sets_skipped = -1",
        "UPDATE session_exercise SET put_off = 2",
        "INSERT INTO machine_load VALUES ('back-squat', 'main', 'dumbbell')",
        "INSERT INTO machine_load VALUES ('no-such-lift', 'main', 'pin')",
        "INSERT INTO kept_swap VALUES ('workout-a', 'main', 'back-squat', 'back-squat')",
        "INSERT INTO kept_swap VALUES ('workout-a', 'main', 'back-squat', 'no-such-lift')",
    ])
    func refused(sql: String) throws {
        _ = try AppDatabase(queue)
        #expect(throws: DatabaseError.self) {
            try queue.write { db in try db.execute(sql: sql) }
        }
    }
}
