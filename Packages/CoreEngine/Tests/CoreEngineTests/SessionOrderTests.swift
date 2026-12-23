import Testing
@testable import CoreEngine

/// A session played through the engine's order, one set at a time.
private struct Playthrough {
    var lifts: [SessionLift]
    var last: SetPosition?

    /// `sets[block][slot]` is each lift's planned sets.
    init(_ sets: [[Int]]) {
        lifts = sets.enumerated().flatMap { block, slots in
            slots.enumerated().map { SessionLift(block: block, slot: $0, planned: $1) }
        }
    }

    var next: SetPosition? {
        RulesEngine.nextSet(in: lifts, after: last)
    }

    /// Where a lift is, named as on the screen: "A2".
    private func index(of tag: String) -> Int {
        let index = lifts.firstIndex { "\(Place.blockLetter($0.block))\($0.slot + 1)" == tag }
        guard let index else { preconditionFailure("No lift \(tag).") }
        return index
    }

    mutating func change(_ tag: String, _ edit: (inout SessionLift) -> Void) {
        edit(&lifts[index(of: tag)])
    }

    /// Logs or skips the next set of `tag`, whatever the order says.
    mutating func log(_ tag: String, skip: Bool = false) {
        let index = index(of: tag)
        last = lifts[index].nextSet
        if skip { lifts[index].skipped += 1 } else { lifts[index].logged += 1 }
    }

    /// Puts `tag` off, as Do it later does.
    mutating func putOff(_ tag: String) {
        lifts = RulesEngine.puttingOff(lifts[index(of: tag)], in: lifts)
    }

    /// The lifts waiting, by tag.
    var waiting: [String] {
        lifts.filter(\.isPutOff).map { "\(Place.blockLetter($0.block))\($0.slot + 1)" }
    }

    /// Logs in the order the engine gives until nothing is left.
    mutating func playOut() -> [String] {
        var order: [String] = []
        while let next, order.count < 100 {
            order.append(next.description)
            log("\(Place.blockLetter(next.block))\(next.slot + 1)")
        }
        return order
    }
}

struct NextSetTests {
    @Test func anUntouchedSessionRunsInThePlansOrder() {
        for sets in [[[3, 3], [3, 3]], [[3, 2], [1]], [[2, 3], [4]], [[2, 2, 2], [], [2]]] {
            var session = Playthrough(sets)
            #expect(session.playOut() == RulesEngine.setOrder(plannedSets: sets).map(\.description))
            #expect(session.next == nil)
        }
    }

    @Test func aSkippedSetIsPassedOverAndKeepsItsNumber() {
        var session = Playthrough([[3, 3]])
        session.log("A1")
        session.log("A2", skip: true)
        #expect(session.playOut() == ["A1 set 2", "A2 set 2", "A1 set 3", "A2 set 3"])
    }

    @Test func aSkippedLiftLeavesItsPartnerInStraightSets() {
        var session = Playthrough([[3, 3], [1]])
        session.log("A1")
        session.change("A2") { $0.skipped = 3 }
        #expect(session.playOut() == ["A1 set 2", "A1 set 3", "B1 set 1"])
    }

    @Test func aLiftPutOffComesBackAtTheEnd() {
        var session = Playthrough([[2, 2], [2]])
        session.log("A1")
        session.log("A2")
        session.change("A2") { $0.isPutOff = true }
        #expect(session.playOut() == ["A1 set 2", "B1 set 1", "B1 set 2", "A2 set 2"])
    }

    @Test func aPairPutOffComesBackAsAPair() {
        var session = Playthrough([[2, 2], [1]])
        session.change("A1") { $0.isPutOff = true }
        session.change("A2") { $0.isPutOff = true }
        #expect(session.playOut() == ["B1 set 1", "A1 set 1", "A2 set 1", "A1 set 2", "A2 set 2"])
    }

    @Test func liftsPutOffFromTwoBlocksComeBackInThePlansOrder() {
        var session = Playthrough([[1, 2], [1, 1]])
        session.change("A2") { $0.isPutOff = true }
        session.change("B1") { $0.isPutOff = true }
        #expect(session.playOut() == ["A1 set 1", "B2 set 1", "A2 set 1", "A2 set 2", "B1 set 1"])
    }

    @Test func puttingOffLeavesTheOthersWaiting() {
        var session = Playthrough([[1, 1], [1]])
        session.putOff("A1")
        session.putOff("A2")
        #expect(session.waiting == ["A1", "A2"])
        #expect(session.playOut() == ["B1 set 1", "A1 set 1", "A2 set 1"])
    }

    @Test func puttingOffTheLastReadyLiftGoesBackToTheOneWaiting() {
        var session = Playthrough([[2], [2], [1]])
        session.change("C1") { $0.logged = 1 }
        session.putOff("A1")
        #expect(session.next?.description == "B1 set 1")
        // A1 is the only other one left, so its wait is over, and the other way round.
        session.putOff("B1")
        #expect(session.waiting == ["B1"])
        #expect(session.next?.description == "A1 set 1")
        session.putOff("A1")
        #expect(session.waiting == ["A1"])
        #expect(session.next?.description == "B1 set 1")
    }

    @Test func aPairStartedWithItsSecondLiftKeepsAlternating() {
        var session = Playthrough([[2, 2]])
        session.log("A2")
        #expect(session.playOut() == ["A1 set 1", "A2 set 2", "A1 set 2"])

        var three = Playthrough([[2, 2, 2]])
        three.log("A2")
        #expect(three.playOut() == ["A3 set 1", "A1 set 1", "A2 set 2", "A3 set 2", "A1 set 2"])
    }

    // Changes if question 190 settles on following you.
    @Test func aLiftFromAnotherBlockLeadsBackToThePlan() {
        var session = Playthrough([[2, 2], [2, 2]])
        session.log("A1")
        session.log("B1")
        #expect(session.next?.description == "A2 set 1")
    }

    @Test func theSkyShowsWhatLoggingTheOpenSetLeadsTo() throws {
        var session = Playthrough([[2, 2], [1]])
        while let open = session.next {
            let lift = try #require(session.lifts.first { $0.block == open.block && $0.slot == open.slot })
            let shown = RulesEngine.setAfter(lift, in: session.lifts)
            session.log("\(Place.blockLetter(open.block))\(open.slot + 1)")
            #expect(session.next == shown, "after \(open)")
        }
    }

    @Test func nothingIsLeftOnceEverySetIsLoggedOrSkipped() {
        var session = Playthrough([[1, 1]])
        session.log("A1")
        session.log("A2", skip: true)
        #expect(session.next == nil)
        #expect(RulesEngine.nextSet(in: [], after: nil) == nil)
    }
}

/// Workout A of the test plan: a squat of 3 sets with a pulldown of 2, resting
/// 30–45 s and 60–90 s, then a plank of 3 that rests 40 s.
struct SessionRestTests {
    let within = IntRange(30, 45)
    let after = IntRange(60, 90)

    private func rest(_ session: Playthrough) throws -> IntRange? {
        let engine = try TestPlan.engine()
        let workout = try #require(engine.program.workout("a"))
        return engine.rest(after: try #require(session.last), in: session.lifts, of: workout)
    }

    @Test func anUntouchedSessionRestsAsThePlanSays() throws {
        let engine = try TestPlan.engine()
        let workout = try #require(engine.program.workout("a"))
        var session = Playthrough([[3, 2], [3]])
        var sets = 0
        while let next = session.next {
            session.log("\(Place.blockLetter(next.block))\(next.slot + 1)")
            let planned = engine.rest(
                afterSet: next.set, slot: next.slot, block: next.block, in: workout, week: try engine.week("normal")
            )
            #expect(try rest(session) == planned, "after \(next)")
            sets += 1
        }
        #expect(sets == 8)
    }

    @Test func aFinishedPartnerMeansStraightSetRest() throws {
        var session = Playthrough([[3, 3], [3]])
        session.log("A1")
        #expect(try rest(session) == within)
        session.change("A2") { $0.skipped = 3 }
        session.log("A1")
        #expect(try rest(session) == after)
    }

    @Test func aPartnerPutOffMeansStraightSetRest() throws {
        var session = Playthrough([[2, 2]])
        session.change("A2") { $0.isPutOff = true }
        session.log("A1")
        #expect(try rest(session) == after)
        // The pulldown comes back next, but not as the squat's partner.
        session.log("A1")
        #expect(session.next?.description == "A2 set 1")
        #expect(try rest(session) == after)
        session.log("A2")
        #expect(try rest(session) == after)
    }

    @Test func aPairPutOffTogetherRestsAsAPair() throws {
        var session = Playthrough([[2, 2]])
        session.change("A1") { $0.isPutOff = true }
        session.change("A2") { $0.isPutOff = true }
        session.log("A1")
        #expect(try rest(session) == within)
        session.log("A2")
        #expect(try rest(session) == after)
    }

    @Test func aPairStartedWithItsSecondLiftRestsByTheRound() throws {
        var session = Playthrough([[2, 2]])
        session.log("A2")
        #expect(try rest(session) == within)
        session.log("A1")
        #expect(try rest(session) == after)
    }

    @Test func aPartnersSetSkippedEarlierEndsTheRound() throws {
        var session = Playthrough([[3, 3]])
        session.log("A2", skip: true)
        session.log("A1")
        #expect(try rest(session) == after)
    }

    /// A lift with a skipped set is still in its partner's round, so the set that
    /// just ended counts by every set that's over, not by the logged ones.
    @Test func aSkippedSetKeepsAPairInTheSameRound() throws {
        var session = Playthrough([[3, 3]])
        session.log("A1")
        session.log("A2")
        session.log("A1", skip: true)
        session.log("A2")
        #expect(try rest(session) == after)
        session.log("A1")
        #expect(session.last?.set == 3)
        #expect(try rest(session) == within)
    }

    @Test func theLastSetHasNoRest() throws {
        var session = Playthrough([[1, 1]])
        session.log("A1")
        session.change("A2") { $0.skipped = 1 }
        #expect(try rest(session) == nil)
    }
}
