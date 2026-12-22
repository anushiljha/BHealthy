import Foundation
import Testing
@testable import CoreEngine

@Suite("Plan changes")
struct PlanChangesTests {
    @Test func findsNothingInTheSamePlan() throws {
        let plan = try TestPlan.program()
        #expect(PlanChanges(from: plan, to: plan).isEmpty)
    }

    @Test func listsAddedDroppedAndRenamedExercises() throws {
        let old = try TestPlan.program()
        let new = try TestPlan.program { json in
            json
                // A typo in an id reads as one exercise dropped and one added.
                .replacingOccurrences(of: #""id": "plank""#, with: #""id": "plnk""#)
                .replacingOccurrences(of: #""exercise": "plank""#, with: #""exercise": "plnk""#)
                .replacingOccurrences(of: #""name": "Squat""#, with: #""name": "Back squat""#)
        }
        let changes = PlanChanges(from: old, to: new)
        #expect(changes.added.map(\.id) == ["plnk"])
        #expect(changes.dropped.map(\.id) == ["plank"])
        #expect(changes.renamed == [.init(id: "squat", from: "Squat", to: "Back squat")])
        #expect(!changes.isEmpty)
        // The new id is caught by the name it kept.
        #expect(changes.changedIDs == [.init(name: "Plank", from: "plank", to: "plnk")])
    }

    @Test func capitalsAndSpacesDontHideAChangedID() throws {
        let old = try TestPlan.program()
        let new = try TestPlan.program { json in
            json
                .replacingOccurrences(of: #""id": "plank", "name": "Plank""#, with: #""id": "plnk", "name": "PL ank""#)
                .replacingOccurrences(of: #""exercise": "plank""#, with: #""exercise": "plnk""#)
        }
        #expect(PlanChanges(from: old, to: new).changedIDs.map(\.to) == ["plnk"])
    }

    @Test func listsWorkoutsWrittenDifferently() throws {
        let old = try TestPlan.program()
        let new = try TestPlan.program { json in
            json.replacingOccurrences(of: #""exercise": "squat", "sets": 3"#, with: #""exercise": "squat", "sets": 4"#)
        }
        let changes = PlanChanges(from: old, to: new)
        #expect(changes.isEmpty)
        #expect(changes.changedWorkouts.first == "A")
        #expect(changes.changedWorkouts.count < old.workouts.count)
        #expect(changes.droppedWorkouts.isEmpty)
        #expect(PlanChanges(from: old, to: old).changedWorkouts.isEmpty)
    }
}
