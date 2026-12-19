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
    }
}
