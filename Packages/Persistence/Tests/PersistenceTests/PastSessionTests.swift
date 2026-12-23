import CoreEngine
import Foundation
import GRDB
import Testing
@testable import Persistence

/// The Train tab's sessions, and deleting one: 30 days in Recently deleted,
/// then gone for good.
struct PastSessionTests {
    let database: AppDatabase
    let imported = Date(timeIntervalSince1970: 1_797_600_000)
    let deleted = Date(timeIntervalSince1970: 1_798_000_000)

    init() throws {
        database = try AppDatabase.inMemory()
    }

    private func importPlan(_ edit: (String) -> String = { $0 }, after seconds: Double = 0) async throws -> StoredPlan {
        let text = edit(try PlanImportTests.sampleText())
        return try await database.importPlan(try PlanCheck.check(Data(text.utf8)), at: imported + seconds)
    }

    /// A finished 50-minute session with one goblet squat set of 8 and one of 1.
    private func addSession(
        id: Int64, plan: Int64, day: String, workout: String = "a", gym: String = "main"
    ) async throws {
        try await database.writer.write { db in
            try db.execute(sql: """
                INSERT INTO session (id, plan_version_id, day, phase, rotation_workout, workout, gym,
                                     week_type, picked_week, started_at, finished_at)
                VALUES (?, ?, ?, 'full-body', 'a', ?, ?, 'normal', 0,
                        ? || ' 17:00:00.000', ? || ' 17:50:10.000')
                """, arguments: [id, plan, day, workout, gym, day, day])
            try db.execute(sql: """
                INSERT INTO session_exercise (id, session_id, block, slot, exercise_id, target_kind, target_low,
                                              target_high, target_single, planned_sets_low, planned_sets_high)
                VALUES (?, ?, 0, 0, 'goblet-squat', 'reps', 8, 12, 0, 3, 3)
                """, arguments: [id * 10, id])
            for (number, count) in [(1, 8), (2, 1)] {
                try db.execute(sql: """
                    INSERT INTO logged_set (id, session_exercise_id, number, weight, count, logged_at)
                    VALUES (?, ?, ?, 50, ?, ? || ' 17:10:00.000')
                    """, arguments: [id * 100 + Int64(number), id * 10, number, count, day])
            }
            try db.execute(
                sql: "INSERT INTO set_drop (set_id, number, weight, count) VALUES (?, 1, 30, 5)",
                arguments: [id * 100 + 1]
            )
        }
    }

    // MARK: The list

    @Test func sessionsComeNewestFirstSummedUp() async throws {
        let plan = try await importPlan()
        let program = try Program.decode(from: Data(plan.document.utf8))
        let away = try #require(program.gyms.first { !$0.isDefault })
        let main = try #require(program.defaultGym)
        try await addSession(id: 1, plan: plan.id, day: "2026-12-14", gym: main.id)
        try await addSession(id: 2, plan: plan.id, day: "2026-12-16", workout: away.workout(for: "a"), gym: away.id)

        let train = try await database.trainSnapshot()
        #expect(train.sessions.map(\.id) == [2, 1])
        #expect(train.recentlyDeleted.isEmpty)
        #expect(train.droppedExercises.isEmpty)

        let first = train.sessions[1].summary
        #expect(first.day == Day(year: 2026, month: 12, day: 14))
        #expect(first.letter == "A")
        #expect(first.gym == nil)
        #expect(first.minutes == 50)
        #expect(first.sets == 2)
        #expect(first.failedSets == 1)
        #expect(first.blocks == [.trained(lift: 0)])
        #expect(train.sessions[0].summary.letter == "A")
        #expect(train.sessions[0].summary.workout == program.workout(away.workout(for: "a"))?.name)
        #expect(train.sessions[0].summary.gym == away.name)
    }

    @Test func aSessionAddedLaterHasNoMinutes() async throws {
        let plan = try await importPlan()
        try await addSession(id: 1, plan: plan.id, day: "2026-12-14")
        try await database.writer.write { db in try db.execute(sql: "UPDATE session SET added_later = 1") }

        #expect(try await database.trainSnapshot().sessions.first?.summary.minutes == nil)
        #expect(try await database.trainSnapshot().sessions.count == 1)
        #expect(try await database.reopenSession(1).live.minutes == nil)
        #expect(try await database.finishedSessions().first?.minutes == nil)
    }

    @Test func aSessionKeepsTheNamesOfThePlanItRanUnder() async throws {
        let first = try await importPlan()
        let name = try #require(try Program.decode(from: Data(first.document.utf8)).workout("a")?.name)
        try await addSession(id: 1, plan: first.id, day: "2026-12-14")
        let second = try await importPlan({
            $0.replacingOccurrences(of: "\"\(name)\"", with: "\"Legs day\"")
        }, after: 60)
        try await addSession(id: 2, plan: second.id, day: "2026-12-16")

        let names = try await database.trainSnapshot().sessions.map(\.summary.workout)
        #expect(names == ["Legs day", name])
    }

    @Test func exercisesThePlanDroppedAreKeptOnceDone() async throws {
        let first = try await importPlan()
        let dropped = { (text: String) in
            text.replacingOccurrences(of: "\"goblet-squat\"", with: "\"goblet-squat-heels-up\"")
        }
        _ = try await importPlan(dropped, after: 60)
        // Never done, so there's nothing to list.
        #expect(try await database.trainSnapshot().droppedExercises.isEmpty)

        try await addSession(id: 1, plan: first.id, day: "2026-12-14")
        let exercises = try await database.trainSnapshot().droppedExercises
        #expect(exercises.map(\.id) == ["goblet-squat"])
    }

    // MARK: Opening one again

    @Test func aFinishedSessionOpensWithThePlanAndHistoryOfItsTime() async throws {
        let first = try await importPlan()
        let name = try #require(try Program.decode(from: Data(first.document.utf8)).workout("a")?.name)
        try await addSession(id: 1, plan: first.id, day: "2026-12-14")
        try await addSession(id: 2, plan: first.id, day: "2026-12-16")
        _ = try await importPlan({ $0.replacingOccurrences(of: "\"\(name)\"", with: "\"Legs day\"") }, after: 60)
        try await addSession(id: 3, plan: first.id + 1, day: "2026-12-18")
        try await database.setWeightStep(2.5, planStep: 5, exercise: "goblet-squat", gym: "main")

        let opened = try await database.reopenSession(2)
        #expect(opened.live.id == 2)
        #expect(opened.live.finishedAt != nil)
        #expect(opened.live.minutes == 50)
        #expect(opened.live.loggedSetCount == 2)
        #expect(opened.program.workout("a")?.name == name)
        #expect(opened.earlier.map(\.day) == [Day(year: 2026, month: 12, day: 14)])
        #expect(opened.weightSteps == ["goblet-squat": 2.5])
    }

    @Test func onlyAFinishedSessionThatIsntDeletedOpens() async throws {
        let plan = try await importPlan()
        try await addSession(id: 1, plan: plan.id, day: "2026-12-14")
        try await addSession(id: 2, plan: plan.id, day: "2026-12-16")
        try await database.deleteSession(1, at: deleted)
        try await database.writer.write { db in
            try db.execute(sql: "UPDATE session SET finished_at = NULL WHERE id = 2")
        }
        for id in [Int64(1), 2, 9] {
            await #expect(throws: SessionError.notFound) { try await database.reopenSession(id) }
        }
    }

    @Test func aFixReachesTheHistoryAndLeavesTheSessionFinished() async throws {
        let plan = try await importPlan()
        try await addSession(id: 1, plan: plan.id, day: "2026-12-14")
        let before = try #require(try await database.finishedSessions().first)

        let fixed = try await database.updateSet(101, weight: 45, count: 9, drops: [])
        #expect(fixed.finishedAt == before.finishedAt)
        let after = try #require(try await database.finishedSessions().first)
        #expect(after.finishedAt == before.finishedAt)
        #expect(after.logged.exercises[0].sets.map(\.weight) == [45, 50])
        #expect(after.logged.exercises[0].sets[0].count == 9)
    }

    @Test func aFinishedSessionKeepsItsOnlySet() async throws {
        let plan = try await importPlan()
        try await addSession(id: 1, plan: plan.id, day: "2026-12-14")
        #expect(try await database.removeSet(102).loggedSetCount == 1)
        await #expect(throws: SessionError.onlySet) { try await database.removeSet(101) }
        #expect(try await database.trainSnapshot().sessions.map(\.summary.sets) == [1])
    }

    // MARK: Deleting

    @Test func aDeletedSessionCountsForNothingUntilItsPutBack() async throws {
        let plan = try await importPlan()
        try await addSession(id: 1, plan: plan.id, day: "2026-12-14")
        try await addSession(id: 2, plan: plan.id, day: "2026-12-16")
        let before = try await database.finishedSessions()

        try await database.deleteSession(2, at: deleted)
        #expect(try await database.finishedSessions().map(\.id) == [1])
        let train = try await database.trainSnapshot()
        #expect(train.sessions.map(\.id) == [1])
        #expect(train.recentlyDeleted.map(\.id) == [2])
        #expect(train.recentlyDeleted[0].deletedAt == deleted)
        #expect(train.recentlyDeleted[0].summary.sets == 2)

        try await database.putBackSession(2)
        #expect(try await database.finishedSessions() == before)
        #expect(try await database.trainSnapshot().recentlyDeleted.isEmpty)
    }

    @Test func recentlyDeletedShowsTheLatestFirst() async throws {
        let plan = try await importPlan()
        for (id, day) in [(Int64(1), "2026-12-14"), (2, "2026-12-16"), (3, "2026-12-18")] {
            try await addSession(id: id, plan: plan.id, day: day)
        }
        try await database.deleteSession(3, at: deleted)
        try await database.deleteSession(1, at: deleted + 60)
        #expect(try await database.trainSnapshot().recentlyDeleted.map(\.id) == [1, 3])
    }

    @Test func onlyAFinishedSessionCanBeDeletedAndOnlyOnce() async throws {
        let plan = try await importPlan()
        try await addSession(id: 1, plan: plan.id, day: "2026-12-14")
        try await database.writer.write { db in
            try db.execute(sql: "UPDATE session SET finished_at = NULL WHERE id = 1")
        }
        await #expect(throws: SessionError.notFound) { try await database.deleteSession(1, at: deleted) }
        await #expect(throws: SessionError.notFound) { try await database.deleteSession(9, at: deleted) }
        await #expect(throws: SessionError.notFound) { try await database.putBackSession(1) }

        _ = try await database.finishSession(1, at: imported)
        try await database.deleteSession(1, at: deleted)
        // Deleting again would start its 30 days over.
        await #expect(throws: SessionError.notFound) { try await database.deleteSession(1, at: deleted + 60) }
        #expect(try await database.trainSnapshot().recentlyDeleted.map(\.deletedAt) == [deleted])
    }

    @Test func afterThirtyDaysItsGoneWithItsSets() async throws {
        let plan = try await importPlan()
        try await addSession(id: 1, plan: plan.id, day: "2026-12-14")
        try await addSession(id: 2, plan: plan.id, day: "2026-12-16")
        try await database.deleteSession(1, at: deleted)
        let thirtyDays: Double = 30 * 24 * 60 * 60

        #expect(try await database.removeOldDeletedSessions(at: deleted + thirtyDays - 1) == 0)
        #expect(try await database.trainSnapshot().recentlyDeleted.map(\.id) == [1])

        #expect(try await database.removeOldDeletedSessions(at: deleted + thirtyDays) == 1)
        #expect(try await database.trainSnapshot().recentlyDeleted.isEmpty)
        let left = try await database.writer.read { db in
            try ["session", "session_exercise", "logged_set", "set_drop"].map { table in
                try Int.fetchOne(db, sql: "SELECT count(*) FROM \(table)") ?? -1
            }
        }
        // The session still in the history is untouched.
        #expect(left == [1, 1, 2, 1])
    }
}
