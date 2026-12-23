import CoreEngine
import Foundation
import GRDB
import Testing
@testable import Persistence

/// What Today reads and writes: sessions in the engine's form, the settings
/// row, weight steps and body weight.
struct TodayStorageTests {
    let database: AppDatabase

    init() throws {
        database = try AppDatabase.inMemory()
        try database.writer.write { db in
            try db.execute(sql: """
                INSERT INTO plan_version (id, imported_at, document)
                    VALUES (1, '2026-12-18 14:00:00.000', '{"name": "Sample plan", "spec_version": "1.0"}');
                INSERT INTO exercise VALUES ('back-squat', 'Barbell back squat', 'total', 1);
                INSERT INTO exercise VALUES ('lat-pulldown', 'Lat pulldown', 'total', 1);
                """)
        }
    }

    func day(_ text: String) throws -> Day {
        try #require(Day(isoText: text))
    }

    /// A session row; `finished` nil leaves it open.
    func addSession(
        id: Int64, day: String, finished: String?, deleted: String? = nil, rotation: String = "a"
    ) async throws {
        try await database.writer.write { db in
            try db.execute(sql: """
                INSERT INTO session (id, plan_version_id, day, phase, rotation_workout, workout, gym,
                                     week_type, picked_week, started_at, finished_at, deleted_at)
                VALUES (?, 1, ?, 'full-body', ?, ?, 'main', 'normal', 0, ? || ' 17:00:00.000', ?, ?)
                """, arguments: [id, day, rotation, rotation, day, finished, deleted])
        }
    }

    // MARK: Sessions

    @Test func aFinishedSessionComesBackInTheEnginesForm() async throws {
        try await addSession(id: 1, day: "2026-12-14", finished: "2026-12-14 18:00:00.000")
        try await database.writer.write { db in
            try db.execute(sql: """
                INSERT INTO session_exercise VALUES (10, 1, 1, 0, 'lat-pulldown', 'reps', 15, 15, 1, 2, 3, NULL, 0, 0);
                INSERT INTO session_exercise VALUES (11, 1, 0, 0, 'back-squat', 'reps', 6, 8, 0, 3, 3, NULL, 0, 0);
                INSERT INTO logged_set VALUES (101, 11, 2, 100, 7, 2, NULL, '2026-12-14 17:20:00.000');
                INSERT INTO logged_set VALUES (100, 11, 1, 100, 8, NULL, 'Felt easy', '2026-12-14 17:10:00.000');
                INSERT INTO logged_set VALUES (102, 10, 1, 80, 15, 1, NULL, '2026-12-14 17:15:00.000');
                INSERT INTO set_drop VALUES (102, 2, 40, 4);
                INSERT INTO set_drop VALUES (102, 1, 60, 6);
                """)
        }

        let sessions = try await database.finishedSessions()
        #expect(sessions.count == 1)
        let stored = try #require(sessions.first)
        #expect(stored.id == 1)
        #expect(stored.gym == "main")
        #expect(stored.finishedAt != nil)
        let expected = LoggedSession(
            day: try day("2026-12-14"),
            phase: "full-body",
            rotationWorkout: "a",
            weekType: "normal",
            exercises: [
                LoggedExercise(
                    exercise: "back-squat",
                    target: Target(.reps, IntRange(6, 8)),
                    plannedSets: IntRange(3, 3),
                    sets: [LoggedSet(weight: 100, count: 8), LoggedSet(weight: 100, count: 7, rir: 2)]
                ),
                LoggedExercise(
                    exercise: "lat-pulldown",
                    target: Target(.reps, IntRange(15)),
                    plannedSets: IntRange(2, 3),
                    block: 1,
                    sets: [LoggedSet(weight: 80, count: 15, rir: 1, drops: [
                        Drop(weight: 60, count: 6), Drop(weight: 40, count: 4),
                    ])]
                ),
            ]
        )
        #expect(stored.logged == expected)
    }

    @Test func historyLeavesOutOpenAndDeletedSessionsAndRunsOldestFirst() async throws {
        try await addSession(id: 1, day: "2026-12-16", finished: "2026-12-16 18:00:00.000", rotation: "b")
        try await addSession(id: 2, day: "2026-12-14", finished: "2026-12-14 18:00:00.000", rotation: "a")
        try await addSession(id: 3, day: "2026-12-15", finished: "2026-12-15 18:00:00.000",
                             deleted: "2026-12-17 09:00:00.000")
        try await addSession(id: 4, day: "2026-12-18", finished: nil, rotation: "c")

        #expect(try await database.finishedSessions().map(\.id) == [2, 1])
        let open = try #require(try await database.openSession())
        #expect(open.id == 4)
        #expect(open.finishedAt == nil)
        #expect(open.logged.rotationWorkout == "c")
    }

    /// When a day begins, taking the test's phone to be on UTC.
    func midnight(_ text: String) throws -> Date {
        try #require(ISO8601DateFormatter().date(from: "\(text)T00:00:00Z"))
    }

    @Test func aSessionLeftOpenOnAnEarlierDayIsSavedAtItsLastSet() async throws {
        try await addSession(id: 1, day: "2026-12-17", finished: nil)
        try await database.writer.write { db in
            try db.execute(sql: """
                INSERT INTO session_exercise VALUES (10, 1, 0, 0, 'back-squat', 'reps', 6, 8, 0, 3, 3, NULL, 0, 0);
                INSERT INTO logged_set VALUES (100, 10, 1, 100, 8, NULL, NULL, '2026-12-17 17:10:00.000');
                INSERT INTO logged_set VALUES (101, 10, 2, 100, 8, NULL, NULL, '2026-12-17 17:25:00.000');
                """)
        }

        #expect(try await database.settleOpenSession(startedBefore: try midnight("2026-12-18")))
        let row = try database.writer.read { db in
            try Row.fetchOne(db, sql: "SELECT day, finished_at FROM session WHERE id = 1")
        }
        let saved = try #require(row)
        #expect(saved["day"] as String == "2026-12-17")
        #expect(saved["finished_at"] as String? == "2026-12-17 17:25:00.000")
        #expect(try await database.openSession() == nil)
    }

    @Test func aSessionLeftOpenWithNothingLoggedIsDropped() async throws {
        try await addSession(id: 1, day: "2026-12-17", finished: nil)
        try await database.writer.write { db in
            try db.execute(sql: "INSERT INTO session_exercise VALUES (10, 1, 0, 0, 'back-squat', 'reps', 6, 8, 0, 3, 3, NULL, 0, 0)")
        }

        #expect(try await database.settleOpenSession(startedBefore: try midnight("2026-12-18")))
        let counts = try await database.writer.read { db in
            (try Int.fetchOne(db, sql: "SELECT count(*) FROM session"),
             try Int.fetchOne(db, sql: "SELECT count(*) FROM session_exercise"))
        }
        #expect(counts.0 == 0)
        #expect(counts.1 == 0)
    }

    @Test func todaysOpenSessionStaysOpen() async throws {
        try await addSession(id: 1, day: "2026-12-18", finished: nil)
        #expect(try await database.settleOpenSession(startedBefore: try midnight("2026-12-18")) == false)
        #expect(try await database.openSession()?.id == 1)
    }

    @Test func aSessionBeingAddedForAnEarlierDayStaysOpen() async throws {
        try await addSession(id: 1, day: "2026-12-16", finished: nil)
        try await database.writer.write { db in
            try db.execute(sql: "UPDATE session SET started_at = '2026-12-18 17:00:00.000', added_later = 1")
        }
        #expect(try await database.settleOpenSession(startedBefore: try midnight("2026-12-18")) == false)
        #expect(try await database.openSession()?.isAddedLater == true)
        #expect(try await database.settleOpenSession(startedBefore: try midnight("2026-12-19")))
    }

    // MARK: Settings

    @Test func settingsStartEmpty() async throws {
        let settings = try await database.settings()
        #expect(settings == AppSettings(phase: nil, gym: nil, gymDay: nil, pickedWeek: nil, lastBackupAt: nil, yourName: nil, goalWeight: nil, bodyWeightUnit: .pounds, planSource: nil))
    }

    @Test func aPickedGymHoldsForItsDayOnly() async throws {
        let friday = try day("2026-12-18")
        try await database.setGym("backup", on: friday)
        let settings = try await database.settings()
        #expect(settings.gym(on: friday) == "backup")
        #expect(settings.gym(on: friday.adding(days: 1)) == nil)

        try await database.setGym(nil, on: friday)
        #expect(try await database.settings().gym(on: friday) == nil)
    }

    @Test func aPhaseChangedByHandIsKept() async throws {
        try await database.setPhase("second-phase")
        #expect(try await database.settings().phase == "second-phase")
    }

    @Test func aPickedWeekIsKeptAndEnded() async throws {
        let pick = WeekPick(type: "lighter", sessionsLeft: 3)
        try await database.setPickedWeek(pick)
        #expect(try await database.settings().pickedWeek == pick)
        try await database.setPickedWeek(nil)
        #expect(try await database.settings().pickedWeek == nil)
    }

    @Test func weightStepsComeByGymThenExercise() async throws {
        try await database.writer.write { db in
            try db.execute(sql: """
                INSERT INTO weight_step VALUES ('back-squat', 'main', 2.5);
                INSERT INTO weight_step VALUES ('lat-pulldown', 'backup', 7.5);
                """)
        }
        let steps = try await database.weightSteps()
        #expect(steps == ["main": ["back-squat": 2.5], "backup": ["lat-pulldown": 7.5]])
    }

    // MARK: Body weight

    @Test func aDayKeepsEveryWeighInUntilItsRemoved() async throws {
        let thursday = try day("2026-12-17")
        let friday = try day("2026-12-18")
        let morning = Date(timeIntervalSince1970: 1_797_580_800)
        #expect(try await database.todaySnapshot().latestBodyWeight == nil)

        try await database.logBodyWeight(170.8, on: friday, at: morning + 86_400)
        try await database.logBodyWeight(170.6, on: friday, at: morning + 90_000)
        // Added last, for the day before.
        try await database.logBodyWeight(171.4, on: thursday, at: morning + 93_600)

        let weights = try await database.todaySnapshot().bodyWeights
        #expect(weights.map(\.pounds) == [171.4, 170.8, 170.6])
        #expect(weights.map(\.day) == [thursday, friday, friday])
        let latest = try #require(weights.last)
        #expect(latest.loggedAt == morning + 90_000)

        try await database.removeBodyWeight(latest.id)
        let left = try await database.todaySnapshot()
        #expect(left.weighIns.map(\.pounds) == [171.4, 170.8])
        #expect(left.latestBodyWeight?.pounds == 170.8)
    }

    @Test func theSnapshotHoldsEveryPiece() async throws {
        try await addSession(id: 1, day: "2026-12-14", finished: "2026-12-14 18:00:00.000")
        try await addSession(id: 2, day: "2026-12-18", finished: nil, rotation: "b")
        try await database.setPickedWeek(WeekPick(type: "lighter", sessionsLeft: 2))
        try await database.logBodyWeight(170, on: try day("2026-12-18"), at: Date(timeIntervalSince1970: 1_797_580_800))

        let snapshot = try await database.todaySnapshot()
        #expect(snapshot.finished.map(\.id) == [1])
        #expect(snapshot.open?.id == 2)
        #expect(snapshot.live?.id == 2)
        #expect(snapshot.settings.pickedWeek?.sessionsLeft == 2)
        #expect(snapshot.latestBodyWeight?.pounds == 170)
        #expect(snapshot.weightSteps.isEmpty)
    }
}
