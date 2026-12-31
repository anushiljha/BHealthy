import GRDB
import Testing
@testable import Persistence

/// The first schema's keys, constraints and indexes, each checked on a fresh
/// database in memory. docs/SCHEMA.md explains why each one is there.
struct SchemaTests {
    let queue: DatabaseQueue

    init() throws {
        queue = try DatabaseQueue()
        _ = try AppDatabase(queue)
        try queue.write { db in
            try db.execute(sql: """
                INSERT INTO plan_version (id, imported_at, document)
                    VALUES (1, '2026-12-18 14:00:00.000', '{"name": "Sample plan", "spec_version": "1.0"}');
                INSERT INTO exercise VALUES ('back-squat', 'Barbell back squat', 'total', 1);
                INSERT INTO exercise VALUES ('lat-pulldown', 'Lat pulldown', 'total', 1);
                """)
        }
    }

    // MARK: The file

    @Test func theSchemaHasItsTables() throws {
        let tables = try queue.read { db in
            try String.fetchAll(db, sql: """
                SELECT name FROM sqlite_master
                WHERE type = 'table' AND name NOT LIKE 'sqlite_%' AND name <> 'grdb_migrations'
                ORDER BY name
                """)
        }
        #expect(tables == [
            "body_weight", "exercise", "kept_swap", "logged_set", "machine_load", "plan_version",
            "routine", "run", "session", "session_exercise", "set_drop", "settings", "weight_step",
        ])
    }

    @Test func theFileIsMarkedAsBHealthy() throws {
        let id = try queue.read { db in try Int.fetchOne(db, sql: "PRAGMA application_id") }
        #expect(id == 0x4248_4C59)  // "BHLY"
    }

    @Test func settingsHasExactlyOneRow() throws {
        let rows = try queue.read { db in try Int.fetchOne(db, sql: "SELECT count(*) FROM settings") }
        #expect(rows == 1)
        expectRefused("INSERT INTO settings (id) VALUES (2)")
    }

    @Test func settingsComeInPairs() {
        expectRefused("UPDATE settings SET gym = 'backup'")
        expectRefused("UPDATE settings SET picked_week_type = 'lighter'")
        expectAllowed("UPDATE settings SET gym = 'backup', gym_day = '2026-12-18'")
        expectAllowed("UPDATE settings SET picked_week_type = 'lighter', picked_week_left = 3")
    }

    // MARK: The plan

    @Test func aPlanVersionNamesItselfFromItsDocument() throws {
        let row = try #require(try queue.read { db in
            try Row.fetchOne(db, sql: "SELECT name, spec_version FROM plan_version WHERE id = 1")
        })
        let name: String = row["name"]
        let specVersion: String = row["spec_version"]
        #expect(name == "Sample plan")
        #expect(specVersion == "1.0")
        expectRefused("""
            INSERT INTO plan_version (imported_at, document)
                VALUES ('2026-12-18 14:00:00.000', '{"spec_version": "1.0"}')
            """)
        #expect(throws: DatabaseError.self) {
            try queue.write { db in
                try db.execute(sql: """
                    INSERT INTO plan_version (imported_at, document)
                        VALUES ('2026-12-18 14:00:00.000', '{"name": ')
                    """)
            }
        }
    }

    @Test(arguments: ["Back Squat", "back_squat", ""])
    func exerciseIdsAreSlugs(id: String) {
        expectRefused("INSERT INTO exercise VALUES (?, 'Squat', 'total', 1)", [id])
    }

    @Test func anExerciseNeedsAKnownLoadAndPlan() {
        expectRefused("INSERT INTO exercise VALUES ('row', 'Row', 'heavy', 1)")
        expectRefused("INSERT INTO exercise VALUES ('row', 'Row', 'total', 9)")
    }

    // MARK: Sessions

    @Test func onlyOneSessionCanBeOpen() throws {
        try insertSession(day: "2026-12-17", finished: false)
        expectRefused(Self.sessionInsert, ["2026-12-18", "2026-12-18 14:00:00.000", nil])
        try insertSession(day: "2026-12-18", finished: true)
    }

    @Test func onlyAFinishedSessionCanBeDeleted() throws {
        let open = try insertSession(day: "2026-12-18", finished: false)
        let finished = try insertSession(day: "2026-12-17", finished: true)
        let delete = "UPDATE session SET deleted_at = '2026-12-18 16:00:00.000' WHERE id = ?"
        expectRefused(delete, [open])
        expectAllowed(delete, [finished])
    }

    @Test(arguments: ["2026-02-30", "2026-2-3", "2026-12-18 14:00", "today"])
    func daysAreCalendarDays(day: String) {
        expectRefused(Self.sessionInsert, [day, "2026-12-18 14:00:00.000", nil])
        expectRefused("INSERT INTO body_weight (day, pounds, logged_at) VALUES (?, 150.5, '2026-12-18 07:00:00.000')", [day])
    }

    @Test func aLeapDayIsADay() {
        expectAllowed("""
            INSERT INTO body_weight (day, pounds, logged_at) VALUES ('2028-02-29', 150.5, '2028-02-29 07:00:00.000')
            """)
    }

    @Test func aSlotKeepsItsTarget() throws {
        let session = try insertSession()
        try insertSlot(session: session, block: 0, slot: 0, target: (6, 10, false))
        try insertSlot(session: session, block: 0, slot: 1, target: (15, 15, true))
        // One number is one number, and each slot appears once.
        #expect(throws: DatabaseError.self) {
            try insertSlot(session: session, block: 0, slot: 2, target: (10, 12, true))
        }
        #expect(throws: DatabaseError.self) {
            try insertSlot(session: session, block: 0, slot: 0, target: (6, 10, false))
        }
    }

    // MARK: Sets

    @Test func aSetRoundTrips() throws {
        let slot = try insertSlot(session: try insertSession())
        try insertSet(slot: slot, number: 1, weight: 185.5, count: 8, rir: nil, note: "seat on 4")
        let row = try #require(try queue.read { db in
            try Row.fetchOne(db, sql: "SELECT weight, count, rir, note FROM logged_set")
        })
        let weight: Double = row["weight"]
        let count: Int = row["count"]
        let rir: Int? = row["rir"]
        let note: String? = row["note"]
        #expect(weight == 185.5)
        #expect(count == 8)
        #expect(rir == nil)
        #expect(note == "seat on 4")
    }

    @Test func setsAreCheckedAsTheyAreLogged() throws {
        let slot = try insertSlot(session: try insertSession())
        try insertSet(slot: slot, number: 1)
        let insert = """
            INSERT INTO logged_set (session_exercise_id, number, weight, count, note, logged_at)
                VALUES (?, ?, ?, ?, ?, '2026-12-18 14:05:00.000')
            """
        expectRefused(insert, [slot, 1, 185, 8, nil])  // set 1 again
        expectRefused(insert, [slot, 2, -5, 8, nil])  // negative weight
        expectRefused(insert, [slot, 2, 185, 8, ""])  // empty note
        expectRefused(insert, [slot, 2, 185, "eight", nil])  // text in a number column
        expectRefused(insert, [999, 1, 185, 8, nil])  // no such slot
    }

    @Test func anExerciseWithHistoryStays() throws {
        try insertSlot(session: try insertSession())
        expectRefused("DELETE FROM exercise WHERE id = 'back-squat'")
        expectRefused("""
            INSERT INTO session_exercise (session_id, block, slot, exercise_id, target_kind,
                target_low, target_high, target_single, planned_sets_low, planned_sets_high)
            VALUES (1, 1, 0, 'no-such-exercise', 'reps', 8, 12, 0, 2, 3)
            """)
    }

    @Test func deletingASessionTakesItsSlotsSetsAndDrops() throws {
        let session = try insertSession()
        let slot = try insertSlot(session: session)
        let set = try insertSet(slot: slot, number: 1)
        expectAllowed("INSERT INTO set_drop VALUES (?, 1, 160, 7)", [set])
        expectAllowed("DELETE FROM session WHERE id = ?", [session])
        let left = try queue.read { db in
            try ["session_exercise", "logged_set", "set_drop", "exercise"].map { table in
                try Int.fetchOne(db, sql: "SELECT count(*) FROM \(table)") ?? -1
            }
        }
        #expect(left == [0, 0, 0, 2])
    }

    // MARK: Body weight

    @Test func aDayTakesAnyNumberOfWeighIns() throws {
        let insert = "INSERT INTO body_weight (day, pounds, logged_at) VALUES ('2026-12-18', ?, ?)"
        expectAllowed(insert, [150.5, "2026-12-18 17:00:00.000"])
        expectAllowed(insert, [149.0, "2026-12-18 18:10:00.000"])
        expectRefused(insert, [0, "2026-12-18 19:00:00.000"])
        expectRefused(insert, [150.0, "this evening"])
        let count = try queue.read { db in try Int.fetchOne(db, sql: "SELECT count(*) FROM body_weight") }
        #expect(count == 2)
    }

    // MARK: Indexes

    @Test func eachQueryPathUsesItsIndex() throws {
        let paths: [(query: String, index: String)] = [
            ("SELECT * FROM session WHERE deleted_at IS NULL ORDER BY day DESC", "session_by_day"),
            ("SELECT * FROM session WHERE finished_at IS NULL", "session_open"),
            ("SELECT * FROM session_exercise WHERE exercise_id = 'back-squat'", "session_exercise_by_exercise"),
            ("SELECT * FROM body_weight ORDER BY day, logged_at, id", "body_weight_by_day"),
        ]
        for path in paths {
            #expect(try plan(path.query).contains(path.index), "\(path.query)")
        }
        // A session's sets are found through the keys, with no table read whole.
        let sets = try plan("""
            SELECT * FROM session_exercise
            JOIN logged_set ON logged_set.session_exercise_id = session_exercise.id
            LEFT JOIN set_drop ON set_drop.set_id = logged_set.id
            WHERE session_exercise.session_id = 1
            """)
        #expect(!sets.contains("SCAN"), "\(sets)")
    }

    @Test func theDatabaseIsConsistent() throws {
        let slot = try insertSlot(session: try insertSession())
        try insertSet(slot: slot, number: 1)
        let (orphans, integrity) = try queue.read { db in
            (
                try Row.fetchAll(db, sql: "PRAGMA foreign_key_check").count,
                try String.fetchOne(db, sql: "PRAGMA integrity_check")
            )
        }
        #expect(orphans == 0)
        #expect(integrity == "ok")
    }

    // MARK: Helpers

    static let sessionInsert = """
        INSERT INTO session (plan_version_id, day, phase, rotation_workout, workout, gym,
            week_type, picked_week, started_at, finished_at)
        VALUES (1, ?, 'build', 'a', 'a', 'main', 'normal', 0, ?, ?)
        """

    @discardableResult
    func insertSession(day: String = "2026-12-18", finished: Bool = true) throws -> Int64 {
        try queue.write { db in
            try db.execute(
                sql: Self.sessionInsert,
                arguments: [day, "\(day) 14:00:00.000", finished ? "\(day) 15:00:00.000" : nil]
            )
            return db.lastInsertedRowID
        }
    }

    @discardableResult
    func insertSlot(
        session: Int64,
        block: Int = 0,
        slot: Int = 0,
        exercise: String = "back-squat",
        target: (low: Int, high: Int, single: Bool) = (6, 10, false)
    ) throws -> Int64 {
        try queue.write { db in
            try db.execute(
                sql: """
                    INSERT INTO session_exercise (session_id, block, slot, exercise_id, target_kind,
                        target_low, target_high, target_single, planned_sets_low, planned_sets_high)
                    VALUES (?, ?, ?, ?, 'reps', ?, ?, ?, 2, 3)
                    """,
                arguments: [session, block, slot, exercise, target.low, target.high, target.single]
            )
            return db.lastInsertedRowID
        }
    }

    @discardableResult
    func insertSet(
        slot: Int64,
        number: Int,
        weight: Double = 185,
        count: Int = 8,
        rir: Int? = 2,
        note: String? = nil
    ) throws -> Int64 {
        try queue.write { db in
            try db.execute(
                sql: """
                    INSERT INTO logged_set (session_exercise_id, number, weight, count, rir, note, logged_at)
                    VALUES (?, ?, ?, ?, ?, ?, '2026-12-18 14:05:00.000')
                    """,
                arguments: [slot, number, weight, count, rir, note]
            )
            return db.lastInsertedRowID
        }
    }

    /// The query plan SQLite picks, one step per line.
    func plan(_ query: String) throws -> String {
        try queue.read { db in
            try Row.fetchAll(db, sql: "EXPLAIN QUERY PLAN \(query)")
                .map { row -> String in row["detail"] }
                .joined(separator: "\n")
        }
    }

    func expectAllowed(
        _ sql: String,
        _ arguments: StatementArguments = [],
        sourceLocation: SourceLocation = #_sourceLocation
    ) {
        #expect(throws: Never.self, sourceLocation: sourceLocation) {
            try queue.write { db in try db.execute(sql: sql, arguments: arguments) }
        }
    }

    /// Expects SQLite to refuse `sql` with a constraint error, and the database
    /// to stay as it was.
    func expectRefused(
        _ sql: String,
        _ arguments: StatementArguments = [],
        sourceLocation: SourceLocation = #_sourceLocation
    ) {
        let error = #expect(throws: DatabaseError.self, sourceLocation: sourceLocation) {
            try queue.write { db in try db.execute(sql: sql, arguments: arguments) }
        }
        #expect(error?.resultCode == ResultCode.SQLITE_CONSTRAINT, sourceLocation: sourceLocation)
    }
}
