import Foundation
import Testing
@testable import CoreEngine

/// Every row of the table in docs/specs/plan-updates.md that the engine answers.
@Suite("Plan updates")
struct PlanUpdateTests {
    private static func checked(_ change: (String) -> String = { $0 }) throws -> CheckedPlan {
        try PlanCheck.check(Data(change(TestPlan.json).utf8))
    }

    private static func inUse(_ plan: CheckedPlan, phase: Int = 0) -> PlanInUse {
        PlanInUse(document: plan.document, program: plan.program, phase: plan.program.phases[phase])
    }

    private static func moreSquats(_ json: String) -> String {
        json.replacingOccurrences(of: #""exercise": "squat", "sets": 3"#, with: #""exercise": "squat", "sets": 4"#)
    }

    private static func newID(_ json: String) -> String {
        json
            .replacingOccurrences(of: #""id": "plank""#, with: #""id": "plnk""#)
            .replacingOccurrences(of: #""exercise": "plank""#, with: #""exercise": "plnk""#)
    }

    private static func otherPhase(_ json: String) -> String {
        json.replacingOccurrences(of: #""id": "three-day", "name": "Three-day""#, with: #""id": "three", "name": "Three a week""#)
    }

    private static func weigh(
        _ plan: CheckedPlan, isLastUsed: Bool = false, inUse: PlanInUse?, isSessionOpen: Bool = false
    ) -> PlanUpdate {
        PlanUpdate.weigh(.success(plan), isLastUsed: isLastUsed, inUse: inUse, isSessionOpen: isSessionOpen)
    }

    @Test func theFileUsedLastChangesNothing() throws {
        // Published, used, and then another plan imported by hand: the hand's
        // choice stays until something new is published.
        let published = try Self.checked(), byHand = try Self.checked(Self.moreSquats)
        guard case .nothing = Self.weigh(published, isLastUsed: true, inUse: Self.inUse(byHand)) else {
            Issue.record("The published file came back by itself.")
            return
        }
        guard case .use = Self.weigh(published, inUse: Self.inUse(byHand)) else {
            Issue.record("A file published since is new.")
            return
        }
    }

    @Test func thePlanInUseChangesNothing() throws {
        let plan = try Self.checked()
        for isSessionOpen in [false, true] {
            guard case .nothing = Self.weigh(plan, inUse: Self.inUse(plan), isSessionOpen: isSessionOpen) else {
                Issue.record("The plan in use isn't an update.")
                return
            }
        }
    }

    @Test func aNewPlanIsPutToUseWithItsChanges() throws {
        guard case .use(let plan, let changes?) = Self.weigh(try Self.checked(Self.moreSquats), inUse: Self.inUse(try Self.checked())) else {
            Issue.record("A new plan with nothing to ask should be used.")
            return
        }
        #expect(plan.document.contains(#""sets": 4"#))
        #expect(changes.changedWorkouts.contains("A"))
    }

    @Test func aFirstPlanIsUsedWithNothingToCompare() throws {
        guard case .use(_, nil) = Self.weigh(try Self.checked(), inUse: nil) else {
            Issue.record("A first plan should be used.")
            return
        }
    }

    @Test func nothingChangesUnderAnOpenSession() throws {
        let inUse = Self.inUse(try Self.checked())
        guard case .wait = Self.weigh(try Self.checked(Self.moreSquats), inUse: inUse, isSessionOpen: true) else {
            Issue.record("A new plan waits for the session.")
            return
        }
        // Nor does a broken one say so in the middle of a workout.
        let broken = Result<CheckedPlan, PlanRejection>.failure(PlanRejection(reason: .problems, problems: []))
        guard case .wait = PlanUpdate.weigh(broken, isLastUsed: false, inUse: inUse, isSessionOpen: true) else {
            Issue.record("A broken plan waits too.")
            return
        }
    }

    @Test func aChangedIDAsksFirst() throws {
        guard case .ask(_, _, let questions) = Self.weigh(try Self.checked(Self.newID), inUse: Self.inUse(try Self.checked())) else {
            Issue.record("A changed id needs a decision.")
            return
        }
        #expect(questions == [.changedIDs([.init(name: "Plank", from: "plank", to: "plnk")])])
    }

    @Test func losingYourPhaseAsksFirst() throws {
        let old = try Self.checked(), new = try Self.checked(Self.otherPhase)
        guard case .ask(_, _, let questions) = Self.weigh(new, inUse: Self.inUse(old)) else {
            Issue.record("Losing the phase you're in needs a decision.")
            return
        }
        #expect(questions == [.phaseGone(from: "Three-day", to: "Three a week")])
        // Losing one you aren't in doesn't.
        guard case .use = Self.weigh(new, inUse: Self.inUse(old, phase: 1)) else {
            Issue.record("Your own phase is still there.")
            return
        }
    }

    @Test func aBrokenFileIsRefusedWithItsProblems() throws {
        let inUse = Self.inUse(try Self.checked())
        let later = TestPlan.json.replacingOccurrences(of: #""spec_version": "1.0""#, with: #""spec_version": "2.0""#)
        for (text, reason) in [("{", PlanRejection.Reason.problems), (later, .needsNewerApp)] {
            let file = Result { () throws(PlanRejection) in try PlanCheck.check(Data(text.utf8)) }
            guard case .refuse(let rejection) = PlanUpdate.weigh(file, isLastUsed: false, inUse: inUse, isSessionOpen: false) else {
                Issue.record("A broken file must never be used.")
                return
            }
            #expect(rejection.reason == reason)
            #expect(!rejection.problems.isEmpty)
        }
    }
}
