import CoreEngine
import Foundation
import GRDB
import Testing
@testable import Persistence

/// Automatic plan updates: migration 3, the address, and a plan saved together
/// with where it came from.
struct PlanSourceTests {
    let date = Date(timeIntervalSince1970: 1_797_900_000)
    let digest = String(repeating: "a", count: 64)
    let address = "https://computer.example.net/plan/plan.json"

    @Test func migrationThreeKeepsTheSettingsAsTheyWere() throws {
        let queue = try DatabaseQueue()
        try AppDatabase.migrator.migrate(queue, upTo: Migration2.identifier)
        try queue.write { db in
            try db.execute(sql: """
                UPDATE settings SET phase = 'full-body', gym = 'main', gym_day = '2026-12-14',
                    picked_week_type = 'lighter', picked_week_left = 2,
                    last_backup_at = '2026-12-14 19:00:00.000', your_name = 'Sam', goal_weight = 175;
                INSERT INTO body_weight VALUES ('2026-12-14', 180.5, '2026-12-14 12:00:00.000');
                """)
        }
        let before = """
            SELECT id, phase, gym, gym_day, picked_week_type, picked_week_left, last_backup_at, your_name, goal_weight
            FROM settings
            """
        func rows() throws -> [Row] {
            try queue.read { db in
                try Row.fetchAll(db, sql: before) + Row.fetchAll(db, sql: "SELECT day, pounds, logged_at FROM body_weight")
            }
        }
        let old = try rows()
        #expect(old.count == 2)
        let database = try AppDatabase(queue)
        #expect(try rows() == old)
        #expect(try database.completedMigrations() == ["v1", "v2", "v3", "v4", "v5", "v6", "v7", "v8"])
        let empty = try queue.read { db in
            try Bool.fetchOne(db, sql: """
                SELECT plan_url IS NULL AND plan_checked_at IS NULL AND plan_digest IS NULL FROM settings
                """)
        }
        #expect(empty == true)
    }

    @Test func updatesTurnOnCheckAndTurnOff() async throws {
        let database = try AppDatabase.inMemory()
        #expect(try await database.settings().planSource == nil)
        let first = PlanSource(address: address, checkedAt: date, digest: digest)
        try await database.setPlanSource(first)
        #expect(try await database.settings().planSource == first)

        // A check that finds nothing new keeps the file last used.
        try await database.setPlanSource(PlanSource(address: address, checkedAt: date + 60, digest: nil))
        let later = try await database.settings().planSource
        #expect(later == PlanSource(address: address, checkedAt: date + 60, digest: digest))

        try await database.setPlanSource(nil)
        #expect(try await database.settings().planSource == nil)
    }

    @Test func onlyAPrivateAddressAndAWholeDigestAreKept() async throws {
        let database = try AppDatabase.inMemory()
        for (address, digest) in [("http://computer.example.net/plan.json", digest), ("https://", digest), (address, "abc")] {
            await #expect(throws: DatabaseError.self) {
                try await database.setPlanSource(PlanSource(address: address, checkedAt: date, digest: digest))
            }
        }
        #expect(try await database.settings().planSource == nil)
    }

    @Test func aPlanIsSavedWithWhereItCameFrom() async throws {
        let database = try AppDatabase.inMemory()
        let sample = try PlanCheck.check(Data(try PlanImportTests.sampleText().utf8))
        let source = PlanSource(address: address, checkedAt: date, digest: digest)
        let saved = try await database.importPlan(sample, at: date, from: source)
        #expect(try await database.currentPlan() == saved)
        #expect(try await database.settings().planSource == source)

        // Importing by hand keeps the address and the file last used, so the
        // published one doesn't come back until something new replaces it.
        try await database.importPlan(sample, at: date + 60)
        #expect(try await database.settings().planSource == source)
    }

    @Test func anImportThatFailsLeavesThePlanAndTheDigest() async throws {
        let database = try AppDatabase.inMemory()
        let sample = try PlanCheck.check(Data(try PlanImportTests.sampleText().utf8))
        let source = PlanSource(address: address, checkedAt: date, digest: digest)
        let saved = try await database.importPlan(sample, at: date, from: source)

        // The last write of the import is refused, after everything else in it.
        let bad = PlanSource(address: "http://elsewhere.example.net", checkedAt: date + 60, digest: String(repeating: "b", count: 64))
        await #expect(throws: DatabaseError.self) {
            try await database.importPlan(sample, at: date + 60, from: bad)
        }
        #expect(try await database.currentPlan() == saved)
        #expect(try await database.settings().planSource == source)
    }
}
