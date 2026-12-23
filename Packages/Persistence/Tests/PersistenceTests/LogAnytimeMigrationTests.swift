import Foundation
import GRDB
import Testing
@testable import Persistence

/// Migration 6, run on a copy of a version 5 database with weigh-ins and a session.
struct LogAnytimeMigrationTests {
    let queue: DatabaseQueue

    init() throws {
        queue = try DatabaseQueue()
        try AppDatabase.migrator.migrate(queue, upTo: Migration5.identifier)
        try queue.write { db in
            try db.execute(sql: """
                INSERT INTO plan_version (id, imported_at, document)
                    VALUES (1, '2026-12-18 14:00:00.000', '{"name": "Sample plan", "spec_version": "1.0"}');
                INSERT INTO body_weight VALUES ('2026-12-18', 180.5, '2026-12-18 12:00:00.000');
                INSERT INTO body_weight VALUES ('2026-12-16', 181.2, '2026-12-19 09:00:00.000');
                """)
            try db.execute(
                sql: SchemaTests.sessionInsert,
                arguments: ["2026-12-18", "2026-12-18 14:00:00.000", "2026-12-18 15:00:00.000"]
            )
        }
    }

    @Test func everyWeighInAndSessionIsKept() throws {
        let sessionColumns = try queue.read { db in try db.columns(in: "session").map(\.name).joined(separator: ", ") }
        func rows() throws -> [Row] {
            try queue.read { db in
                try Row.fetchAll(db, sql: "SELECT day, pounds, logged_at FROM body_weight ORDER BY day")
                    + Row.fetchAll(db, sql: "SELECT \(sessionColumns) FROM session")
            }
        }
        let before = try rows()
        #expect(before.count == 3)

        _ = try AppDatabase(queue)

        #expect(try rows() == before)
        let addedLater = try queue.read { db in try Int.fetchOne(db, sql: "SELECT added_later FROM session") }
        #expect(addedLater == 0)
    }

    @Test func aDayThatHadOneTakesAnother() async throws {
        let database = try AppDatabase(queue)
        try await database.writer.write { db in
            try db.execute(sql: """
                INSERT INTO body_weight (day, pounds, logged_at) VALUES ('2026-12-18', 179, '2026-12-18 13:00:00.000')
                """)
        }
        let snapshot = try await database.todaySnapshot()
        #expect(snapshot.weighIns.map(\.pounds) == [181.2, 180.5, 179])
        #expect(Set(snapshot.bodyWeights.map(\.id)).count == 3)
    }

    @Test func theMarkIsYesOrNo() throws {
        _ = try AppDatabase(queue)
        #expect(throws: DatabaseError.self) {
            try queue.write { db in try db.execute(sql: "UPDATE session SET added_later = 2") }
        }
    }
}
