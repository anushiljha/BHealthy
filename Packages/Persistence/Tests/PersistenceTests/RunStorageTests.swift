import CoreEngine
import Foundation
import GRDB
import Testing
@testable import Persistence

/// Walk-runs: migration 7, and saving, changing and removing one.
struct RunStorageTests {
    let stage = RunStage(id: "run-1", rounds: 5, jogSeconds: 60, walkSeconds: 150)
    let evening = Date(timeIntervalSince1970: 1_798_585_200)

    private func run(
        on date: Int, stage: RunStage? = nil, jogged: Int = 300, feel: RunFeel? = nil, at start: Date? = nil
    ) throws -> FinishedRun {
        let start = start ?? evening
        return FinishedRun(
            logged: LoggedRun(
                day: try #require(Day(year: 2026, month: 12, day: date)), stage: stage ?? self.stage,
                joggedSeconds: jogged, feel: feel
            ),
            seconds: 1530, startedAt: start, finishedAt: start + 1600
        )
    }

    @Test func migrationSevenKeepsAVersionSixDatabaseAsItWas() throws {
        let queue = try DatabaseQueue()
        try AppDatabase.migrator.migrate(queue, upTo: Migration6.identifier)
        try queue.write { db in
            try db.execute(sql: """
                INSERT INTO plan_version (id, imported_at, document)
                    VALUES (1, '2026-12-18 14:00:00.000', '{"name": "Sample plan", "spec_version": "1.0"}');
                INSERT INTO body_weight VALUES (1, '2026-12-18', 180.5, '2026-12-18 12:00:00.000');
                """)
            try db.execute(
                sql: SchemaTests.sessionInsert,
                arguments: ["2026-12-18", "2026-12-18 14:00:00.000", "2026-12-18 15:00:00.000"]
            )
        }
        func rows() throws -> [[Row]] {
            try queue.read { db in
                try ["plan_version", "session", "body_weight", "settings"].map {
                    try Row.fetchAll(db, sql: "SELECT * FROM \($0)")
                }
            }
        }
        let before = try rows()
        #expect(before.allSatisfy { $0.count == 1 })
        _ = try AppDatabase(queue)
        #expect(try rows() == before)
        #expect(try queue.read { db in try Int.fetchOne(db, sql: "SELECT count(*) FROM run") } == 0)
    }

    @Test func aRunComesBackAsItWasSaved() async throws {
        let database = try AppDatabase.inMemory()
        let nonstop = RunStage(id: "run-6", rounds: 1, jogSeconds: 1500)
        // Saved out of order, read by day.
        let later = try await database.saveRun(try run(on: 29, stage: nonstop, jogged: 1500), at: evening)
        let earlier = try await database.saveRun(try run(on: 26, jogged: 240, feel: .hard), at: evening)

        let runs = try await database.todaySnapshot().runs
        #expect(runs.map(\.id) == [earlier, later])
        #expect(runs.map(\.logged.stage) == [stage, nonstop])
        #expect(runs.map(\.logged.joggedSeconds) == [240, 1500])
        #expect(runs.map(\.logged.feel) == [.hard, nil])
        #expect(runs[0].seconds == 1530)
        #expect(runs[0].startedAt == evening)
        #expect(runs[0].finishedAt == evening + 1600)
    }

    @Test func howItFeltCanBeSaidLaterAndMakesACopyDue() async throws {
        let database = try AppDatabase.inMemory()
        let id = try await database.saveRun(try run(on: 29), at: evening)
        #expect(try await database.logState() == LogState(newestEntry: evening, sessions: 0))

        let morning = evening + 40_000
        try await database.setFeel(.hurt, ofRun: id, at: morning)
        #expect(try await database.todaySnapshot().runs.map(\.logged.feel) == [.hurt])
        #expect(try await database.logState() == LogState(newestEntry: morning, sessions: 0))
        #expect(try await database.contents().runs == 1)
    }

    @Test func aRemovedRunIsGone() async throws {
        let database = try AppDatabase.inMemory()
        let id = try await database.saveRun(try run(on: 29), at: evening)
        try await database.removeRun(id)
        #expect(try await database.todaySnapshot().runs.isEmpty)
        #expect(try await database.contents().runs == 0)
    }

    @Test(arguments: [0, 301])
    func aRunNeedsSomeJoggingAndNoMoreThanItsStage(jogged: Int) async throws {
        let database = try AppDatabase.inMemory()
        await #expect(throws: DatabaseError.self) {
            try await database.saveRun(try run(on: 29, jogged: jogged), at: evening)
        }
    }

    @Test func runsAreReadByDayWithTheirIndex() throws {
        let queue = try DatabaseQueue()
        _ = try AppDatabase(queue)
        let plan = try queue.read { db in
            try Row.fetchAll(db, sql: "EXPLAIN QUERY PLAN SELECT stage FROM run ORDER BY day, started_at, id")
                .map { row -> String in row["detail"] }.joined(separator: "\n")
        }
        #expect(plan.contains("run_by_day"))
    }
}
