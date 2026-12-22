import CoreEngine
import Foundation
import GRDB
import Testing
@testable import Persistence

/// Pounds or kilograms for body weight: migration 5, and a switch that never
/// touches a stored weight.
struct BodyWeightUnitStorageTests {
    @Test func migrationFiveKeepsAVersionFourDatabaseAsItWas() throws {
        let queue = try DatabaseQueue()
        try AppDatabase.migrator.migrate(queue, upTo: Migration4.identifier)
        try queue.write { db in
            try db.execute(sql: """
                INSERT INTO body_weight VALUES ('2026-12-14', 180.5, '2026-12-14 12:00:00.000');
                UPDATE settings SET phase = 'full-body', gym = 'main', gym_day = '2026-12-14',
                    last_backup_at = '2026-12-14 19:00:00.000', your_name = 'Sam', goal_weight = 175;
                """)
        }
        // The columns it had then, so the new one doesn't count as a change.
        let selects = try queue.read { db in
            try ["body_weight", "settings"].map { table in
                let columns = try db.columns(in: table).map(\.name).joined(separator: ", ")
                return "SELECT \(columns) FROM \(table)"
            }
        }
        let before = try queue.read { db in try selects.map { try Row.fetchAll(db, sql: $0) } }
        #expect(before.allSatisfy { $0.count == 1 })

        _ = try AppDatabase(queue)

        let after = try queue.read { db in try selects.map { try Row.fetchAll(db, sql: $0) } }
        #expect(after == before)
        let unit = try queue.read { db in try String.fetchOne(db, sql: "SELECT body_weight_unit FROM settings") }
        #expect(unit == "lb")
    }

    @Test func switchingBackAndForthChangesNoWeight() async throws {
        let database = try AppDatabase.inMemory()
        let weights = [180.5, 170.6, 199.9, BodyWeightUnit.kilograms.pounds(81.9)]
        for (offset, pounds) in weights.enumerated() {
            let day = Day(ordinal: 20_000 + offset)
            try await database.logBodyWeight(pounds, on: day, at: Date(timeIntervalSince1970: 0))
        }
        try await database.setGoalWeight(175.3)

        for unit in [BodyWeightUnit.kilograms, .pounds, .kilograms, .pounds, .kilograms] {
            try await database.setBodyWeightUnit(unit)
            let snapshot = try await database.todaySnapshot()
            #expect(snapshot.settings.bodyWeightUnit == unit)
            #expect(snapshot.settings.goalWeight == 175.3)
            #expect(snapshot.weighIns.map(\.pounds) == weights)
        }
    }

    @Test func onlyPoundsOrKilograms() async throws {
        let database = try AppDatabase.inMemory()
        #expect(try await database.settings().bodyWeightUnit == .pounds)
        for refused in ["'stone'", "NULL"] {
            await #expect(throws: DatabaseError.self) {
                try await database.writer.write { db in
                    try db.execute(sql: "UPDATE settings SET body_weight_unit = \(refused)")
                }
            }
        }
    }
}
