import CoreEngine
import Foundation
import GRDB
import Testing
@testable import Persistence

/// Skipping, putting off and swapping lifts, and the choices that outlive a
/// session: plates or a pin, and the swaps you kept.
struct LiftChoiceStorageTests {
    let database: AppDatabase
    let imported = Date(timeIntervalSince1970: 1_797_600_000)

    init() async throws {
        database = try AppDatabase.inMemory()
        try await database.importPlan(try PlanCheck.check(try PlanImportTests.sampleData()), at: imported)
    }

    /// A squat on plates, a pulldown on a pin and a bird dog, three, three and
    /// two sets.
    func plan(skippingPulldown skipped: Int = 0) async throws -> SessionStart {
        let version = try #require(try await database.currentPlan()).id
        return SessionStart(
            planVersionID: version,
            day: try #require(Day(year: 2026, month: 12, day: 22)),
            phase: "full-body", rotationWorkout: "a", workout: "a", gym: "main",
            weekType: "normal", pickedWeek: false,
            slots: [
                PlannedSlot(
                    block: 0, slot: 0, exercise: "barbell-back-squat", target: Target(.reps, IntRange(6, 8)),
                    plannedSets: IntRange(3), loadedWith: .plates
                ),
                PlannedSlot(
                    block: 0, slot: 1, exercise: "lat-pulldown", target: Target(.reps, IntRange(10, 12)),
                    plannedSets: IntRange(3), loadedWith: .pin, skippedSets: skipped
                ),
                PlannedSlot(
                    block: 1, slot: 0, exercise: "bird-dog", target: Target(.reps, IntRange(8)),
                    plannedSets: IntRange(1, 2)
                ),
            ],
            startedAt: at(0)
        )
    }

    func at(_ minutes: Double) -> Date {
        imported + minutes * 60
    }

    // MARK: Before and at Start

    @Test func aSessionLooksTheSameBeforeItsSaved() async throws {
        let start = try await plan(skippingPulldown: 3)
        let before = LiveSession(before: start)
        #expect(try await database.liveSession() == nil)

        let saved = try await database.startSession(start)
        #expect(before.slots.map(\.lift) == saved.slots.map(\.lift))
        #expect(before.slots.map(\.exercise) == saved.slots.map(\.exercise))
        #expect(before.slots.map(\.loadedWith) == saved.slots.map(\.loadedWith))
        #expect(before.workout == saved.workout)
        #expect(Set(before.slots.map(\.id)).count == 3)
    }

    @Test func startSavesWhatEachLiftLoadsWithAndTheSkips() async throws {
        let session = try await database.startSession(try await plan(skippingPulldown: 3))
        #expect(session.slots.map(\.loadedWith) == [.plates, .pin, nil])
        #expect(session.slots.map(\.skippedSets) == [0, 3, 0])
        #expect(session.slots.allSatisfy { !$0.isPutOff })

        // The engine reads the same from an open or a finished session.
        let open = try #require(try await database.openSession())
        #expect(open.logged.exercises.map(\.loadedWith) == [.plates, .pin, nil])
        #expect(open.logged.plannedSetCount == 5)
    }

    // MARK: Skipping

    @Test func skippingStopsAtTheSetsNotLogged() async throws {
        let session = try await database.startSession(try await plan())
        let squat = session.slots[0].id
        _ = try await database.logSet(inSlot: squat, weight: 90, count: 8, drops: [], at: at(5))

        let one = try await database.skipSets(1, inSlot: squat)
        #expect(one.slots[0].lift.state == .halfDone(setsLeft: 1))
        let rest = try await database.skipSets(9, inSlot: squat)
        #expect(rest.slots[0].skippedSets == 2)
        #expect(rest.slots[0].lift.state == .finished)
        let back = try await database.skipSets(0, inSlot: squat)
        #expect(back.slots[0].lift.state == .halfDone(setsLeft: 2))
        // Only that lift changed.
        #expect(back.slots.dropFirst().allSatisfy { $0.skippedSets == 0 })
    }

    @Test func aSkippedSetCanBeLoggedAfterAll() async throws {
        let session = try await database.startSession(try await plan(skippingPulldown: 3))
        let pulldown = session.slots[1].id
        let logged = try await database.logSet(inSlot: pulldown, weight: 100, count: 12, drops: [], at: at(5))
        #expect(logged.slots[1].skippedSets == 2)
        #expect(logged.slots[1].lift.state == .finished)
    }

    @Test func loggingLeavesTheSkipsThatStillFit() async throws {
        let session = try await database.startSession(try await plan())
        let squat = session.slots[0].id
        _ = try await database.skipSets(1, inSlot: squat)
        let logged = try await database.logSet(inSlot: squat, weight: 90, count: 8, drops: [], at: at(5))
        #expect(logged.slots[0].skippedSets == 1)
        #expect(logged.slots[0].lift.setsLeft == 1)
    }

    @Test func aSkippedSetTakenBackLeavesTheOnesToGo() async throws {
        let session = try await database.startSession(try await plan())
        let squat = session.slots[0].id
        _ = try await database.skipSets(1, inSlot: squat)
        let logged = try await database.logSet(
            inSlot: squat, weight: 90, count: 8, drops: [], replacingSkipped: true, at: at(5)
        )
        #expect(logged.slots[0].skippedSets == 0)
        #expect(logged.slots[0].lift.setsLeft == 2)
    }

    // MARK: Mixing pairs

    @Test func theLiftThatHasWaitedLongestIsKnownFromTheTimes() async throws {
        let session = try await database.startSession(try await plan())
        let (squat, pulldown, birdDog) = (session.slots[0].id, session.slots[1].id, session.slots[2].id)
        for (minutes, slot) in [(5.0, pulldown), (7.0, squat), (9.0, birdDog)] {
            _ = try await database.logSet(inSlot: slot, weight: 20, count: 8, drops: [], at: at(minutes))
        }

        // Read again, as after the app was closed. The plan has the squat first.
        let open = try #require(try await database.liveSession())
        let next = RulesEngine.nextSet(in: open.slots.map(\.lift), after: open.lastLogged)
        #expect(next == SetPosition(block: 0, slot: 1, set: 2))
    }

    // MARK: Putting off and swapping

    @Test func aLiftPutOffWaitsUntilTakenBack() async throws {
        let session = try await database.startSession(try await plan())
        let squat = session.slots[0].id
        #expect(try await database.setPutOff(true, inSlot: squat).slots.map(\.isPutOff) == [true, false, false])
        #expect(try await database.liveSession()?.slots[0].lift.state == .putOff)
        #expect(try await database.setPutOff(false, inSlot: squat).slots.allSatisfy { !$0.isPutOff })
    }

    @Test func puttingOneOffCanEndAnothersWait() async throws {
        let session = try await database.startSession(try await plan())
        let (squat, pulldown) = (session.slots[0].id, session.slots[1].id)
        _ = try await database.setPutOff(true, inSlot: squat)
        let swapped = try await database.setPutOff([squat: false, pulldown: true])
        #expect(swapped.slots.map(\.isPutOff) == [false, true, false])
    }

    @Test func aSwapTakesOverTheSlot() async throws {
        let session = try await database.startSession(try await plan())
        let squat = session.slots[0]
        let swapped = try await database.swapExercise(inSlot: squat.id, for: "goblet-squat", loadedWith: .dumbbell)
        #expect(swapped.slots[0].exercise == "goblet-squat")
        #expect(swapped.slots[0].loadedWith == .dumbbell)
        #expect(swapped.slots[0].target == squat.target)
        #expect(swapped.slots[0].plannedSets == squat.plannedSets)
        #expect(swapped.slots[0].id == squat.id)
    }

    @Test func aSwapIsKeptInTheSameStep() async throws {
        let session = try await database.startSession(try await plan())
        let squat = session.slots[0].id
        func kept(_ swap: String) -> KeptSwap {
            KeptSwap(workout: "a", gym: "main", exercise: "barbell-back-squat", swap: swap)
        }
        _ = try await database.swapExercise(
            inSlot: squat, for: "goblet-squat", loadedWith: .dumbbell, keeping: kept("goblet-squat")
        )
        #expect(try await database.keptSwaps() == [kept("goblet-squat")])

        // Back for today only: the kept one stays.
        _ = try await database.swapExercise(inSlot: squat, for: "barbell-back-squat", loadedWith: .plates)
        #expect(try await database.keptSwaps() == [kept("goblet-squat")])
        // Back from now on, which ends it.
        let back = try await database.swapExercise(
            inSlot: squat, for: "barbell-back-squat", loadedWith: .plates, keeping: kept("barbell-back-squat")
        )
        #expect(back.slots[0].exercise == "barbell-back-squat")
        #expect(try await database.keptSwaps().isEmpty)

        // A lift with a set stays, and so does what's kept.
        _ = try await database.logSet(inSlot: squat, weight: 90, count: 8, drops: [], at: at(5))
        await #expect(throws: SessionError.hasSets) {
            _ = try await database.swapExercise(
                inSlot: squat, for: "goblet-squat", loadedWith: .dumbbell, keeping: kept("goblet-squat")
            )
        }
        #expect(try await database.keptSwaps().isEmpty)
    }

    @Test func aLiftWithASetKeepsItsExercise() async throws {
        let session = try await database.startSession(try await plan())
        let squat = session.slots[0].id
        _ = try await database.logSet(inSlot: squat, weight: 90, count: 8, drops: [], at: at(5))
        await #expect(throws: SessionError.hasSets) {
            _ = try await database.swapExercise(inSlot: squat, for: "goblet-squat", loadedWith: .dumbbell)
        }
        #expect(try await database.liveSession()?.slots[0].exercise == "barbell-back-squat")
    }

    @Test func aLiftThatIsntThereIsSaidSo() async throws {
        await #expect(throws: SessionError.notFound) { _ = try await database.skipSets(1, inSlot: 99) }
        await #expect(throws: SessionError.notFound) { _ = try await database.setPutOff(true, inSlot: 99) }
    }

    // MARK: Choices that stay

    @Test func platesOrAPinIsKeptPerGymWhereItIsntThePlans() async throws {
        try await database.setMachineLoad(.plates, planLoad: .pin, exercise: "lat-pulldown", gym: "main")
        #expect(try await database.machineLoads() == ["main": ["lat-pulldown": .plates]])
        #expect(try await database.todaySnapshot().machineLoads == ["main": ["lat-pulldown": .plates]])

        try await database.setMachineLoad(.pin, planLoad: .pin, exercise: "lat-pulldown", gym: "main")
        #expect(try await database.machineLoads().isEmpty)
    }

    @Test func switchingALiftsLoadChangesTheSessionAndStays() async throws {
        let session = try await database.startSession(try await plan())
        let pulldown = session.slots[1].id
        _ = try await database.logSet(inSlot: pulldown, weight: 45, count: 12, drops: [], at: at(5))

        let plates = try await database.switchLoad(.plates, planLoad: .pin, inSlot: pulldown)
        #expect(plates.slots.map(\.loadedWith) == [.plates, .plates, nil])
        #expect(plates.slots[1].sets.map(\.weight) == [45])
        #expect(try await database.machineLoads() == ["main": ["lat-pulldown": .plates]])

        // Back to the plan's own, so there's nothing left to keep.
        let pin = try await database.switchLoad(.pin, planLoad: .pin, inSlot: pulldown)
        #expect(pin.slots[1].loadedWith == .pin)
        #expect(try await database.machineLoads().isEmpty)
    }

    @Test func aKeptSwapIsReplacedAndEnded() async throws {
        func kept(_ swap: String) -> KeptSwap {
            KeptSwap(workout: "a", gym: "main", exercise: "barbell-back-squat", swap: swap)
        }
        try await database.keepSwap(kept("push-up"))
        try await database.keepSwap(kept("goblet-squat"))
        #expect(try await database.keptSwaps() == [kept("goblet-squat")])
        #expect(try await database.todaySnapshot().keptSwaps == [kept("goblet-squat")])

        try await database.keepSwap(kept("barbell-back-squat"))
        #expect(try await database.keptSwaps().isEmpty)
    }

    @Test func aNewPlanDropsTheSwapsItNoLongerLists() async throws {
        let squat = KeptSwap(workout: "a", gym: "main", exercise: "barbell-back-squat", swap: "goblet-squat")
        let press = KeptSwap(workout: "a", gym: "main", exercise: "db-bench-press", swap: "push-up")
        try await database.keepSwap(squat)
        try await database.keepSwap(press)

        let edited = try PlanImportTests.sampleText()
            .replacingOccurrences(of: "\"swaps\": [\"goblet-squat\"]", with: "\"swaps\": [\"push-up\"]")
        try await database.importPlan(try PlanCheck.check(Data(edited.utf8)), at: imported + 60)
        #expect(try await database.keptSwaps() == [press])
    }
}
