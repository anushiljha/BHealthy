import CoreEngine
import Foundation
import GRDB
import Testing
@testable import Persistence

/// Saving a checked plan: one transaction that adds a plan version, updates
/// the exercise catalogue and keeps every logged set's exercise.
struct PlanImportTests {
    let database: AppDatabase
    let sample: CheckedPlan
    let imported = Date(timeIntervalSince1970: 1_797_600_000)

    init() throws {
        database = try AppDatabase.inMemory()
        sample = try PlanCheck.check(try Self.sampleData())
    }

    @Test func beforeAnyImportThereIsNoPlan() async throws {
        #expect(try await database.currentPlan() == nil)
    }

    @Test func importingSavesTheFileAndItsExercises() async throws {
        let saved = try await database.importPlan(sample, at: imported)
        #expect(saved.name == "Sample plan: three-day full body")
        #expect(saved.document == sample.document)
        #expect(saved.importedAt == imported)
        #expect(try await database.currentPlan() == saved)

        let versions = try await database.writer.read { db in
            try Int64.fetchAll(db, sql: "SELECT last_plan_version_id FROM exercise")
        }
        #expect(versions.count == 48)
        #expect(versions.allSatisfy { $0 == saved.id })
    }

    @Test func aNewVersionKeepsWhatItDrops() async throws {
        let first = try await database.importPlan(sample, at: imported)
        let renamed = try Self.sampleText()
            .replacingOccurrences(of: "\"goblet-squat\"", with: "\"goblet-squat-heels-up\"")
            .replacingOccurrences(of: "\"Barbell back squat\"", with: "\"Back squat\"")
        let second = try await database.importPlan(try PlanCheck.check(Data(renamed.utf8)), at: imported + 60)

        #expect(second.id > first.id)
        #expect(try await database.currentPlan() == second)
        let exercises = try await database.writer.read { db in
            try Row.fetchAll(db, sql: "SELECT id, name, last_plan_version_id FROM exercise").map { row in
                let id: String = row["id"]
                let name: String = row["name"]
                let version: Int64 = row["last_plan_version_id"]
                return (id: id, name: name, version: version)
            }
        }
        let byID = Dictionary(uniqueKeysWithValues: exercises.map { ($0.id, $0) })
        #expect(exercises.count == 49)
        #expect(byID["goblet-squat"]?.version == first.id)
        #expect(byID["goblet-squat-heels-up"]?.version == second.id)
        #expect(byID["barbell-back-squat"]?.name == "Back squat")
        let versions = try await database.writer.read { db in try Int.fetchOne(db, sql: "SELECT count(*) FROM plan_version") }
        #expect(versions == 2)
    }

    @Test func aPlanCantChangeUnderAnOpenSession() async throws {
        let first = try await database.importPlan(sample, at: imported)
        try await database.writer.write { db in
            try db.execute(sql: """
                INSERT INTO session (plan_version_id, day, phase, rotation_workout, workout, gym,
                    week_type, picked_week, started_at)
                VALUES (?, '2026-12-18', 'full-body', 'a', 'a', 'main', 'normal', 0, '2026-12-18 18:00:00.000')
                """, arguments: [first.id])
        }
        await #expect(throws: PlanImportError.sessionOpen) {
            try await database.importPlan(sample, at: imported + 60)
        }
        #expect(try await database.currentPlan() == first)
    }

    @Test func settingsTheNewVersionLacksGoBack() async throws {
        try await database.importPlan(sample, at: imported)
        try await database.writer.write { db in
            try db.execute(sql: """
                UPDATE settings SET phase = 'old-phase', gym = 'old-gym', gym_day = '2026-12-18',
                    picked_week_type = 'ease-in', picked_week_left = 2
                WHERE id = 1
                """)
        }
        try await database.importPlan(sample, at: imported + 60)
        let settings = try await database.writer.read { db in
            try Row.fetchAll(db, sql: "SELECT phase, gym, gym_day, picked_week_type, picked_week_left FROM settings")
                .map { row in
                    let phase: String? = row["phase"]
                    let gym: String? = row["gym"]
                    let gymDay: String? = row["gym_day"]
                    let weekType: String? = row["picked_week_type"]
                    let weekLeft: Int? = row["picked_week_left"]
                    return [phase, gym, gymDay, weekType, weekLeft.map(String.init)]
                }
        }
        // The sample still has the picked week type, so it stays.
        #expect(settings == [[nil, nil, nil, "ease-in", "2"]])
    }

    @Test func aDatabaseFileOpensAndReopens() async throws {
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("BHealthyTests-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: folder) }

        let saved = try await AppDatabase.open(in: folder).importPlan(sample, at: imported)
        let reopened = try AppDatabase.open(in: folder)
        #expect(try reopened.completedMigrations() == ["v1", "v2", "v3", "v4", "v5", "v6", "v7", "v8"])
        #expect(try await reopened.currentPlan() == saved)
    }

    // MARK: Helpers

    static func sampleText() throws -> String {
        String(decoding: try sampleData(), as: UTF8.self)
    }

    /// The public sample plan, found from this file's place in the repo.
    static func sampleData() throws -> Data {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // PersistenceTests
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent() // Persistence
            .deletingLastPathComponent() // Packages
            .deletingLastPathComponent()
        return try Data(contentsOf: root.appendingPathComponent("samples/sample-plan.json"))
    }
}
