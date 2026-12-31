import Foundation
import Testing
@testable import CoreEngine

/// The same cases as tools/test_validate_plan.py, so the app and the PC agree
/// on which files pass, plus the plain words the app shows.
@Suite("Plan check")
struct PlanCheckTests {
    let slot = Sample.firstSlot

    // MARK: The rules themselves

    @Test func theSchemaCopyMatchesTheRepo() throws {
        let file = try RepoFile.text("docs/specs/program.schema.json")
        #expect(ProgramSchema.json == file.trimmingCharacters(in: .newlines))
    }

    @Test func theSchemaUsesOnlyKeywordsTheCheckKnows() {
        var unknown: [String] = []
        var patterns: Set<String> = []
        func walk(_ schema: JSONValue) {
            guard let members = schema.members else { return }
            for member in members {
                if !SchemaCheck.knownKeywords.contains(member.key) {
                    unknown.append(member.key)
                }
                switch member.key {
                case "properties", "$defs":
                    member.value.members?.forEach { walk($0.value) }
                case "items", "additionalProperties", "propertyNames":
                    walk(member.value)
                case "oneOf":
                    member.value.array?.forEach(walk)
                case "pattern":
                    if let pattern = member.value.string {
                        patterns.insert(pattern)
                    }
                default:
                    break
                }
            }
        }
        walk(SchemaCheck.root)
        #expect(unknown.isEmpty)
        #expect(patterns == [SchemaCheck.idPattern])
    }

    @Test func idsAreLowercaseRunsJoinedBySingleHyphens() {
        let id = SchemaCheck.idPattern
        #expect(SchemaCheck.matches("lat-pulldown", pattern: id))
        #expect(SchemaCheck.matches("a1", pattern: id))
        for bad in ["", "-a", "a-", "a--b", "Lat", "a_b", "a b", "é"] {
            #expect(!SchemaCheck.matches(bad, pattern: id), "\(bad)")
        }
    }

    // MARK: Files that pass

    @Test func theSamplePlanIsClean() throws {
        let plan = try PlanCheck.check(try RepoFile.data("samples/sample-plan.json"))
        #expect(plan.warnings.isEmpty)
        #expect(plan.program.workouts.count == 4)
        #expect(plan.program.exercises.count == 48)
        #expect(plan.program.walkRun?.stages.count == 6)
        #expect(plan.document.hasPrefix("{"))
    }

    @Test func aByteOrderMarkIsDropped() throws {
        let data = Data([0xEF, 0xBB, 0xBF]) + (try RepoFile.data("samples/sample-plan.json"))
        let plan = try PlanCheck.check(data)
        #expect(plan.document.hasPrefix("{"))
    }

    @Test func aWeekTypeIsKeptForWeeksPickedByHand() throws {
        let result = try Sample.check { plan in
            plan.set([.key("weeks"), .key("types"), .index(2)], to: try json("""
                {"id": "lighter", "name": "Lighter week", "rir": [3, 4], "rir_overrides_slots": true, "max_sets": 2}
                """))
        }
        let plan = try result.get()
        #expect(plan.warnings.isEmpty)
    }

    @Test func anUnusedExerciseOnlyWarns() throws {
        let result = try Sample.check { plan in
            plan.set([.key("exercises"), .index(48)], to: try json(#"{"id": "front-squat", "name": "Front squat", "load": "total"}"#))
        }
        let warnings = try result.get().warnings.map(\.description)
        #expect(warnings == ["Exercise “Front squat”: isn't used by any workout or swap"])
    }

    // MARK: Files that fail, in the Python tests' order

    @Test func anUnknownKeyFails() throws {
        let problems = try Sample.problems { $0.set(slot + [.key("repz")], to: try json("10")) }
        #expect(problems == ["Workout A, A1: “repz” isn't a key the plan format knows"])
    }

    @Test func aMissingExerciseFails() throws {
        let problems = try Sample.problems { $0.set(slot + [.key("exercise")], to: .string("barbell-back-sqat")) }
        #expect(problems == ["Workout A, A1: no exercise called “barbell-back-sqat”"])
    }

    @Test func aMissingSwapFails() throws {
        let problems = try Sample.problems { $0.set(slot + [.key("swaps")], to: try json(#"["front-squat"]"#)) }
        #expect(problems == ["Workout A, A1, swap 1: no exercise called “front-squat”"])
    }

    @Test func anExerciseCantBeItsOwnSwap() throws {
        let problems = try Sample.problems { $0.set(slot + [.key("swaps")], to: try json(#"["barbell-back-squat"]"#)) }
        #expect(problems == ["Workout A, A1, swap 1: an exercise can't be its own swap"])
    }

    @Test func aMinAboveItsMaxFails() throws {
        let problems = try Sample.problems { $0.set(slot + [.key("reps")], to: try json("[8, 6]")) }
        #expect(problems == ["Workout A, A1, reps: [8, 6] has its min above its max"])
    }

    @Test(arguments: [false, true])
    func aSlotNeedsExactlyOneTarget(twoTargets: Bool) throws {
        let problems = try Sample.problems { plan in
            if twoTargets {
                plan.set(slot + [.key("seconds")], to: try json("30"))
            } else {
                plan.set(slot + [.key("reps")], to: nil)
            }
        }
        #expect(problems == ["Workout A, A1: needs exactly one target: reps, seconds, meters or steps"])
    }

    @Test func aNumberOutOfRangeFails() throws {
        let problems = try Sample.problems { $0.set(slot + [.key("sets")], to: try json("40")) }
        #expect(problems == ["Workout A, A1, sets: 40 should be a whole number from 1 to 10, or a [min, max] pair of them"])
    }

    @Test func aWholeNumberMustBeWrittenAsOne() throws {
        let problems = try Sample.problems { $0.set(slot + [.key("sets")], to: try json("3.0")) }
        #expect(problems.count == 1)
    }

    @Test func aBadIDFails() throws {
        let problems = try Sample.problems { $0.set([.key("exercises"), .index(0), .key("id")], to: .string("Barbell Back Squat")) }
        #expect(problems == ["Exercise “Barbell back squat”, id: “Barbell Back Squat” isn't an id: use lowercase letters, digits and single hyphens"])
    }

    @Test func anIDUsedTwiceFails() throws {
        let problems = try Sample.problems { plan in
            let first = plan.value(at: [.key("exercises"), .index(0)])
            plan.set([.key("exercises"), .index(48)], to: first)
        }
        #expect(problems == ["Exercise “Barbell back squat”: the id “barbell-back-squat” is used twice"])
    }

    @Test func twoDefaultGymsFail() throws {
        let problems = try Sample.problems { $0.set([.key("gyms"), .index(1), .key("default")], to: .bool(true)) }
        #expect(problems == ["gyms: exactly one gym needs \"default\": true; there are 2"])
    }

    @Test func aSubstituteForAWorkoutOutsideTheRotationFails() throws {
        let problems = try Sample.problems { $0.set([.key("gyms"), .index(1), .key("substitutes"), .key("d")], to: .string("backup")) }
        #expect(problems == ["Gym “Backup gym”, substitute for “d”: “d” isn't a workout in any rotation"])
    }

    @Test func anOverlappingCalendarFails() throws {
        let problems = try Sample.problems { plan in
            plan.set([.key("weeks"), .key("calendar"), .index(1)], to: try json(#"{"weeks": [1, 2], "type": "normal"}"#))
        }
        #expect(problems == ["weeks, calendar entry 2: week 1 is already in calendar entry 1"])
    }

    @Test func dropSetsOnBodyweightFail() throws {
        let problems = try Sample.problems { plan in
            let plank = try #require(plan["exercises"]?.array?.firstIndex { $0["id"] == .string("plank") })
            plan.set([.key("exercises"), .index(plank), .key("drop_sets")], to: .bool(true))
        }
        #expect(problems.contains("Exercise “Plank”: it's bodyweight, so it can't have drop sets"))
    }

    @Test func dropSetsNeedReps() throws {
        let problems = try Sample.problems { plan in
            let carry = try #require(plan["exercises"]?.array?.firstIndex { $0["id"] == .string("farmer-carry") })
            plan.set([.key("exercises"), .index(carry), .key("drop_sets")], to: .bool(true))
        }
        #expect(!problems.isEmpty)
        #expect(problems.allSatisfy { $0.hasSuffix("“farmer-carry” allows drop sets, so its slot must count reps") })
    }

    @Test func aNewerFormatAsksForANewerApp() throws {
        let result = try Sample.check { $0.set([.key("spec_version")], to: .string("2.0")) }
        guard case .failure(let rejection) = result else {
            Issue.record("A 2.0 plan passed")
            return
        }
        #expect(rejection.reason == .needsNewerApp)
    }

    @Test func anUnknownMinorVersionFails() throws {
        let problems = try Sample.problems { $0.set([.key("spec_version")], to: .string("1.9")) }
        #expect(problems == ["spec_version: should be one of “1.0”, “1.1”, “1.2”, “1.3”, “1.4”"])
    }

    @Test func aWeeklyTargetIsOptionalAndItsFloorStaysUnderFull() throws {
        let without = try Sample.problems { plan in
            plan.set([.key("weekly_target")], to: nil)
            plan.set([.key("spec_version")], to: .string("1.0"))
        }
        #expect(without.isEmpty)
        let problems = try Sample.problems { $0.set([.key("weekly_target"), .key("floor")], to: try json("4")) }
        #expect(problems == ["weekly_target: floor 4 is above full 3"])
    }

    @Test func everyProblemIsListedInFileOrder() throws {
        let problems = try Sample.problems { plan in
            plan.set([.key("units")], to: .string("kg"))
            plan.set(slot + [.key("cue")], to: .string(""))
            plan.set([.key("exercises"), .index(1), .key("load")], to: .string("heavy"))
        }
        #expect(problems == [
            "units: should be “lb”",
            "Workout A, A1, cue: is empty",
            "Exercise “Goblet squat”, load: should be one of “per_hand”, “total”, “assistance”, “bodyweight”",
        ])
    }

    // MARK: Reading the file

    @Test func aBrokenWalkRunFails() throws {
        let stages: [PathKey] = [.key("walk_run"), .key("stages")]
        #expect(try Sample.problems { $0.set(stages + [.index(1), .key("id")], to: .string("run-1")) }
            == ["Walk-run, stage 2: the id “run-1” is used twice"])
        #expect(try Sample.problems { $0.set(stages + [.index(0), .key("walk_seconds")], to: nil) }
            == ["Walk-run, stage 1: more than one round needs “walk_seconds” between them"])
        #expect(try Sample.problems { $0.set(stages, to: .array([])) }.count == 1)
        #expect(try Sample.problems { $0.set(stages + [.index(0), .key("jog_seconds")], to: try json("0")) }.count == 1)
        #expect(try Sample.problems { $0.set([.key("walk_run"), .key("runs_per_stage")], to: nil) }.count == 1)
    }

    @Test func aBrokenRoutineFails() throws {
        let moves: [PathKey] = [.key("routine"), .key("moves")]
        #expect(try Sample.problems { $0.set(moves + [.index(2), .key("hold"), .key("times")], to: try json("0")) }
            == ["Routine, move “Plank”, hold, times: 0 is below the lowest allowed, 1"])
        #expect(try Sample.problems { $0.set(moves, to: .array([])) }.count == 1)
        #expect(try Sample.problems { $0.set(moves + [.index(0), .key("name")], to: nil) }.count == 1)
    }

    @Test func aPlanWithoutARoutineIsFine() throws {
        let plan = try Sample.check { $0.set([.key("routine")], to: nil) }.get()
        #expect(plan.program.routine == nil)
        #expect(plan.program.walkRun != nil)
    }

    @Test func aPlanWithoutAWalkRunIsFine() throws {
        let plan = try Sample.check { $0.set([.key("walk_run")], to: nil) }.get()
        #expect(plan.program.walkRun == nil)
    }

    @Test(arguments: [
        (#"{"name": "a", "name": "b"}"#, "the key “name” appears twice in one object"),
        (#"{"weight": NaN}"#, "NaN and Infinity aren't numbers JSON allows"),
        (#"{"weight": -Infinity}"#, "NaN and Infinity aren't numbers JSON allows"),
        ("[1, 2]", "must hold one JSON object, in { }"),
        ("{", "expected a key in double quotes"),
        (#"{"a": 1,}"#, "expected a key in double quotes"),
        (#"{"a": 01}"#, "a number can't start with 0"),
        ("{} {}", "there's more after the end of the JSON"),
    ])
    func filesAreReadStrictly(text: String, message: String) {
        do {
            _ = try PlanCheck.check(Data(text.utf8))
            Issue.record("\(text) passed")
        } catch {
            #expect(error.problems.map(\.message) == [message])
        }
    }

    @Test func aParseErrorSaysWhereItIs() {
        do {
            _ = try PlanCheck.check(Data("{\n  \"a\": 1,\n  \"a\": 2\n}".utf8))
            Issue.record("A repeated key passed")
        } catch {
            #expect(error.problems.map(\.place) == ["Line 3, column 3"])
        }
    }

    @Test func anOversizedFileFails() {
        do {
            _ = try PlanCheck.check(Data(repeating: 0x20, count: PlanCheck.maxBytes + 1))
            Issue.record("A huge file passed")
        } catch {
            #expect(error.problems.map(\.message) == ["is 1,000,001 bytes; a plan can be at most 1,000,000"])
        }
    }

    @Test func aFileThatIsntUTF8Fails() {
        #expect(throws: PlanRejection.self) { try PlanCheck.check(Data([0x7B, 0xFF, 0x7D])) }
    }

    @Test func deepNestingIsRefusedNotCrashedOn() {
        let text = String(repeating: "[", count: 10_000) + String(repeating: "]", count: 10_000)
        #expect(throws: PlanRejection.self) { try PlanCheck.check(Data(text.utf8)) }
    }

    // MARK: Plain words

    @Test func placesUseTheNamesInTheFile() throws {
        let plan = try JSONParser.parse(TestPlan.json)
        let workoutA: [PathKey] = [.key("workouts"), .index(0)]
        #expect(Place.describe(workoutA + [.key("blocks"), .index(0), .key("slots"), .index(1)], in: plan) == "Workout “A”, A2")
        #expect(Place.describe(workoutA + [.key("blocks"), .index(1), .key("slots"), .index(0)], in: plan) == "Workout “A”, block B")
        #expect(Place.describe(workoutA + [.key("blocks"), .index(1), .key("rest"), .key("within_round")], in: plan)
            == "Workout “A”, block B, rest, within_round")
        #expect(Place.describe([.key("phases"), .index(1), .key("rotation"), .index(0)], in: plan) == "Phase “Two-day”, rotation item 1")
        #expect(Place.describe([.key("warmups"), .index(0), .key("items"), .index(0)], in: plan) == "Warm-up “Warm-up”, item “Rower”")
        #expect(Place.describe([], in: plan) == "The plan")
        #expect(Place.jsonPath(workoutA + [.key("blocks"), .index(1)]) == "$.workouts[0].blocks[1]")
    }

    @Test func bigNumbersAreGroupedInThrees() {
        #expect(PlanCheck.grouped(999) == "999")
        #expect(PlanCheck.grouped(1_000) == "1,000")
        #expect(PlanCheck.grouped(1_234_567) == "1,234,567")
    }
}
