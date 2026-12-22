import Foundation
import Testing
@testable import CoreEngine

struct ProgramTests {
    /// The repo's sample plan, so these types can't drift from the format.
    @Test func readsTheSamplePlan() throws {
        let repoRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()  // CoreEngineTests
            .deletingLastPathComponent()  // Tests
            .deletingLastPathComponent()  // CoreEngine
            .deletingLastPathComponent()  // Packages
            .deletingLastPathComponent()
        let data = try Data(contentsOf: repoRoot.appendingPathComponent("samples/sample-plan.json"))
        let program = try Program.decode(from: data)

        #expect(program.specVersion == "1.2")
        #expect(program.weeklyTarget == WeeklyTarget(floor: 2, full: 3))
        // Written in the file, then filled in from the load.
        #expect(program.exercise("barbell-back-squat")?.defaultLoadedWith == .plates)
        #expect(program.exercise("goblet-squat")?.defaultLoadedWith == .dumbbell)
        #expect(program.exercise("db-bench-press")?.loadedWith == nil)
        #expect(program.exercise("db-bench-press")?.defaultLoadedWith == .dumbbell)
        #expect(program.exercise("lat-pulldown")?.defaultLoadedWith == .pin)
        #expect(program.restartDays == 7)
        #expect(program.phases.first?.rotation == ["a", "b", "c"])
        #expect(program.defaultGym?.id == "main")
        #expect(program.gym("backup")?.workout(for: "a") == "backup")
        #expect(program.gym("main")?.workout(for: "a") == "a")
        #expect(program.progression.deload?.afterFailedSessions == 2)
        #expect(program.rest.withinRound == IntRange(30, 45))
        #expect(program.warmups?.first?.rampUp?.count == 2)

        let slots = program.workouts.flatMap { $0.blocks.flatMap(\.slots) }
        #expect(slots.contains { $0.target.kind == .seconds })
        #expect(slots.contains { $0.target.kind == .meters })
        for slot in slots {
            #expect(program.exercise(slot.exercise) != nil, "\(slot.exercise) isn't in the exercise list")
        }
    }

    @Test func readsSnakeCaseKeysAndDefaults() throws {
        let program = try TestPlan.program()
        let pulldown = try #require(program.workout("a")?.blocks[0].slots[1])
        #expect(pulldown.lastSetRIR == IntRange(0, 1))
        #expect(pulldown.rir == nil)
        #expect(pulldown.swaps.isEmpty)

        let plank = try #require(program.workout("a")?.blocks[1])
        #expect(plank.rest == Rest(withinRound: IntRange(20), afterRound: IntRange(40)))
        #expect(plank.slots[0].target == Target(.seconds, IntRange(30, 45)))

        #expect(program.weekType("ease-in")?.overridesSlots == true)
        #expect(program.weekType("normal")?.overridesSlots == false)
        #expect(program.gym("home")?.isDefault == false)
        #expect(program.exercise("squat")?.defaultStep == 5)
        #expect(program.exercise("squat")?.allowsDropSets == false)
        #expect(program.exercise("db-press")?.load == .perHand)
    }

    @Test func refusesASlotWithoutExactlyOneTarget() {
        let twoTargets = { (json: String) in
            json.replacingOccurrences(of: #""reps": 15, "rir": 2"#, with: #""reps": 15, "seconds": 30"#)
        }
        #expect(throws: DecodingError.self) { try TestPlan.program(twoTargets) }

        let noTarget = { (json: String) in
            json.replacingOccurrences(of: #""reps": 15, "rir": 2"#, with: #""rir": 2"#)
        }
        #expect(throws: DecodingError.self) { try TestPlan.program(noTarget) }
    }

    @Test(arguments: [
        ("Lat pulldown", "lat pulldown"), ("Romanian deadlift", "Romanian deadlift"),
        ("T-bar row", "T-bar row"), ("EZ-bar curl", "EZ-bar curl"), ("Plank", "plank"),
    ])
    func aNameFitsInASentence(name: String, expected: String) throws {
        let program = try TestPlan.program {
            $0.replacingOccurrences(of: #""name": "Lat pulldown""#, with: "\"name\": \"\(name)\"")
        }
        #expect(try #require(program.exercise("pulldown")).nameInSentence == expected)
    }
}
