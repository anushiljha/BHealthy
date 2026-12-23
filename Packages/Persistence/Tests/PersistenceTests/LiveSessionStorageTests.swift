import CoreEngine
import Foundation
import GRDB
import Testing
@testable import Persistence

/// What the live session writes: the session and its slots at Start, each set
/// as it's logged, RIR, notes, fixes, and Finish.
struct LiveSessionStorageTests {
    let database: AppDatabase
    let squat = Target(.reps, IntRange(6, 8))
    let pulldown = Target(.reps, IntRange(15))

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

    func start(picked: Bool = false, weekType: String = "normal") async throws -> LiveSession {
        try await database.startSession(SessionStart(
            planVersionID: 1,
            day: try #require(Day(year: 2026, month: 12, day: 20)),
            phase: "full-body",
            rotationWorkout: "a",
            workout: "a",
            gym: "main",
            weekType: weekType,
            pickedWeek: picked,
            slots: [
                PlannedSlot(block: 0, slot: 0, exercise: "back-squat", target: squat, plannedSets: IntRange(3)),
                PlannedSlot(block: 0, slot: 1, exercise: "lat-pulldown", target: pulldown, plannedSets: IntRange(2, 3)),
            ],
            startedAt: Date(timeIntervalSince1970: 1_797_000_000)
        ))
    }

    func at(_ minutes: Double) -> Date {
        Date(timeIntervalSince1970: 1_797_000_000 + minutes * 60)
    }

    // MARK: Start

    @Test func startSavesEverySlotWithItsTargetAndPlannedSets() async throws {
        let session = try await start()
        #expect(session.finishedAt == nil)
        #expect(session.slots.map(\.exercise) == ["back-squat", "lat-pulldown"])
        #expect(session.slots[0].target == squat)
        #expect(session.slots[1].target == pulldown)
        #expect(session.slots[1].plannedSets == IntRange(2, 3))
        #expect(session.loggedSetCount == 0)

        // Today counts against the planned sets as soon as the session starts.
        let open = try #require(try await database.openSession())
        #expect(open.logged.plannedSetCount == 6)
        #expect(try await database.liveSession() == session)
    }

    @Test func onlyOneSessionCanBeOpen() async throws {
        _ = try await start()
        await #expect(throws: SessionError.alreadyOpen) {
            _ = try await start()
        }
    }

    // MARK: Sets

    @Test func aSetLoggedByItsNumberIsLoggedOnce() async throws {
        let squatSlot = try await start().slots[0].id
        let first = try await database.logSet(
            inSlot: squatSlot, asNumber: 1, weight: 185, count: 8, drops: [], at: at(5)
        )
        #expect(first.slots[0].sets.map(\.number) == [1])
        // The same button again, tapped before it was redrawn.
        await #expect(throws: SessionError.notNext) {
            _ = try await database.logSet(
                inSlot: squatSlot, asNumber: 1, weight: 185, count: 8, drops: [], at: at(5.01)
            )
        }
        #expect(try await database.liveSession() == first)
        let second = try await database.logSet(
            inSlot: squatSlot, asNumber: 2, weight: 185, count: 7, drops: [], at: at(8)
        )
        #expect(second.slots[0].sets.map(\.count) == [8, 7])
    }

    @Test func setsAreNumberedInOrderAsTheyreLogged() async throws {
        let session = try await start()
        let squatSlot = session.slots[0].id
        _ = try await database.logSet(inSlot: squatSlot, weight: 185, count: 8, drops: [], at: at(5))
        let after = try await database.logSet(inSlot: squatSlot, weight: 185, count: 7, drops: [], at: at(8))

        let sets = after.slots[0].sets
        #expect(sets.map(\.number) == [1, 2])
        #expect(sets.map(\.count) == [8, 7])
        #expect(sets[1].loggedAt == at(8))
        #expect(after.loggedSetCount == 2)
    }

    @Test func dropsAreSavedInOrder() async throws {
        let session = try await start()
        let drops = [Drop(weight: 60, count: 8), Drop(weight: 40, count: 6)]
        let after = try await database.logSet(inSlot: session.slots[1].id, weight: 80, count: 12, drops: drops, at: at(5))
        #expect(after.slots[1].sets[0].drops == drops)

        let finished = try await database.finishSession(session.id, at: at(30))
        #expect(finished)
        let stored = try #require(try await database.finishedSessions().first)
        #expect(stored.logged.exercises[1].sets == [LoggedSet(weight: 80, count: 12, drops: drops)])
    }

    @Test func rirAndANoteCanBeSetAndCleared() async throws {
        let session = try await start()
        let logged = try await database.logSet(inSlot: session.slots[0].id, weight: 185, count: 8, drops: [], at: at(5))
        let setID = logged.slots[0].sets[0].id

        var after = try await database.setRIR(2, forSet: setID)
        after = try await database.setNote("  Knees caved a bit ", forSet: setID)
        #expect(after.slots[0].sets[0].rir == 2)
        #expect(after.slots[0].sets[0].note == "Knees caved a bit")

        after = try await database.setRIR(nil, forSet: setID)
        after = try await database.setNote("   ", forSet: setID)
        #expect(after.slots[0].sets[0].rir == nil)
        #expect(after.slots[0].sets[0].note == nil)
    }

    @Test func aFixKeepsRIRAndNoteAndReplacesTheDrops() async throws {
        let session = try await start()
        let logged = try await database.logSet(
            inSlot: session.slots[1].id, weight: 80, count: 12, drops: [Drop(weight: 60, count: 8)], at: at(5)
        )
        let setID = logged.slots[1].sets[0].id
        _ = try await database.setRIR(1, forSet: setID)
        _ = try await database.setNote("Grip gave out", forSet: setID)

        let fixed = try await database.updateSet(setID, weight: 85, count: 11, drops: [])
        let set = fixed.slots[1].sets[0]
        #expect(set.weight == 85)
        #expect(set.count == 11)
        #expect(set.drops.isEmpty)
        #expect(set.rir == 1)
        #expect(set.note == "Grip gave out")
    }

    @Test func removingASetMovesTheLaterOnesUp() async throws {
        let session = try await start()
        let slot = session.slots[0].id
        var after = try await database.logSet(inSlot: slot, weight: 185, count: 8, drops: [], at: at(5))
        after = try await database.logSet(inSlot: slot, weight: 185, count: 7, drops: [], at: at(8))
        after = try await database.logSet(inSlot: slot, weight: 185, count: 6, drops: [], at: at(11))

        after = try await database.removeSet(after.slots[0].sets[0].id)
        #expect(after.slots[0].sets.map(\.number) == [1, 2])
        #expect(after.slots[0].sets.map(\.count) == [7, 6])

        // The next set logged follows on.
        after = try await database.logSet(inSlot: slot, weight: 185, count: 6, drops: [], at: at(14))
        #expect(after.slots[0].sets.map(\.number) == [1, 2, 3])
    }

    // MARK: Ending

    @Test func finishSavesTheSession() async throws {
        let session = try await start()
        _ = try await database.logSet(inSlot: session.slots[0].id, weight: 185, count: 8, drops: [], at: at(5))
        #expect(try await database.finishSession(session.id, at: at(40)))

        #expect(try await database.liveSession() == nil)
        let stored = try #require(try await database.finishedSessions().first)
        #expect(stored.finishedAt == at(40))
        #expect(stored.logged.loggedSetCount == 1)
    }

    @Test func aSessionWithNothingLoggedIsDroppedOnFinishOrLeave() async throws {
        let first = try await start()
        #expect(try await database.finishSession(first.id, at: at(1)) == false)
        #expect(try await database.liveSession() == nil)

        let second = try await start()
        #expect(try await database.leaveSession(second.id))
        #expect(try await database.liveSession() == nil)
        #expect(try await database.finishedSessions().isEmpty)
    }

    @Test func leavingWithSetsKeepsTheSessionOpen() async throws {
        let session = try await start()
        _ = try await database.logSet(inSlot: session.slots[0].id, weight: 185, count: 8, drops: [], at: at(5))
        #expect(try await database.leaveSession(session.id) == false)
        #expect(try await database.liveSession()?.id == session.id)
    }

    @Test func finishingUnderAPickedWeekCountsItDown() async throws {
        try await database.setPickedWeek(WeekPick(type: "lighter", sessionsLeft: 2))

        let first = try await start(picked: true, weekType: "lighter")
        _ = try await database.logSet(inSlot: first.slots[0].id, weight: 165, count: 8, drops: [], at: at(5))
        try await database.finishSession(first.id, at: at(30))
        #expect(try await database.settings().pickedWeek == WeekPick(type: "lighter", sessionsLeft: 1))

        let second = try await start(picked: true, weekType: "lighter")
        _ = try await database.logSet(inSlot: second.slots[0].id, weight: 165, count: 8, drops: [], at: at(65))
        try await database.finishSession(second.id, at: at(90))
        #expect(try await database.settings().pickedWeek == nil)
    }

    @Test func anOrdinarySessionLeavesThePickedWeekAlone() async throws {
        try await database.setPickedWeek(WeekPick(type: "lighter", sessionsLeft: 3))
        let session = try await start()
        _ = try await database.logSet(inSlot: session.slots[0].id, weight: 185, count: 8, drops: [], at: at(5))
        try await database.finishSession(session.id, at: at(30))
        #expect(try await database.settings().pickedWeek == WeekPick(type: "lighter", sessionsLeft: 3))
    }

    @Test func aSessionSettledOnALaterDayCountsThePickedWeekDownToo() async throws {
        try await database.setPickedWeek(WeekPick(type: "lighter", sessionsLeft: 3))
        let session = try await start(picked: true, weekType: "lighter")
        _ = try await database.logSet(inSlot: session.slots[0].id, weight: 165, count: 8, drops: [], at: at(5))

        let nextDay = try #require(Day(year: 2026, month: 12, day: 21))
        #expect(try await database.settleOpenSession(before: nextDay))
        #expect(try await database.settings().pickedWeek == WeekPick(type: "lighter", sessionsLeft: 2))
    }

    // MARK: Weight steps

    @Test func aStepOtherThanThePlansIsKeptPerGym() async throws {
        try await database.setWeightStep(2.5, planStep: 5, exercise: "back-squat", gym: "main")
        #expect(try await database.weightSteps() == ["main": ["back-squat": 2.5]])

        try await database.setWeightStep(5, planStep: 5, exercise: "back-squat", gym: "main")
        #expect(try await database.weightSteps().isEmpty)
    }
}
