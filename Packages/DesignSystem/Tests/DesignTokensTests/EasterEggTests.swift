import Testing
@testable import DesignTokens

struct PettingTests {
    @Test func shePurrsThenRollsOver() {
        var petting = Petting()
        petting.stroke(Petting.purrsAfter - 1)
        #expect(petting.mood == .still)
        petting.stroke(1)
        #expect(petting.mood == .purring)
        petting.stroke(Petting.rollsAfter - Petting.purrsAfter - 1)
        #expect(petting.mood == .purring)
        petting.stroke(1)
        #expect(petting.mood == .onHerBack)
        petting.stroke(5)
        #expect(petting.mood == .onHerBack)
    }

    @Test func sheKeepsHoldOfHerUmbrella() {
        var petting = Petting()
        petting.stroke(5000, canRoll: false)
        #expect(petting.mood == .purring)
    }

    @Test func restingStartsOver() {
        var petting = Petting()
        petting.stroke(5000)
        petting.rest()
        #expect(petting.mood == .still)
        petting.stroke(Petting.purrsAfter - 1)
        #expect(petting.mood == .still)
        petting.stroke(-100)
        petting.stroke(1)
        #expect(petting.mood == .purring)
    }
}

struct PeekTests {
    @Test func aSmallPullShowsNothing() {
        #expect(Peek(pull: 0).rise == 0)
        #expect(Peek(pull: -40).rise == 0)
        #expect(Peek(pull: 28).rise == 0)
        #expect(Peek(pull: 0).corner == 0)
    }

    @Test func sheComesUpWithThePageAndStops() {
        let rises = stride(from: 0.0, through: 200, by: 10).map { Peek(pull: $0).rise }
        #expect(zip(rises, rises.dropFirst()).allSatisfy { $0 <= $1 })
        #expect(rises.last == Peek.height)
        // She never comes up out of the gap the page left.
        for pull in stride(from: 0.0, through: 200, by: 5) {
            #expect(Peek(pull: pull).rise <= pull)
        }
        #expect(!Peek(pull: 60).isOut)
        #expect(Peek(pull: 100).isOut)
        #expect(Peek(pull: 400).corner == Radius.sheet)
    }

    @Test func sheLeansTowardTheFinger() {
        let middle = Peek.middle(of: 402)
        #expect(Peek.lean(toward: middle, in: 402) == 0)
        #expect(Peek.lean(toward: 0, in: 402) == -Peek.mostLean)
        #expect(Peek.lean(toward: middle + 60, in: 402) > 0)
        #expect(Peek.lean(toward: 100, in: 0) == 0)
    }
}

struct AskedFlowerTests {
    let layout = StepLayout(steps: 3, width: 402)
    /// Nine flowers, the last a gold one.
    let heights = (0..<9).map { StepLayout.flowerHeight($0, isGold: $0 == 8) }

    @Test func aTapOnEachFlowerFindsIt() {
        for (index, spot) in layout.flowerSpots(9).enumerated() {
            let head = StepLayout.Place(x: spot.x, y: spot.y - heights[index])
            #expect(layout.flower(at: head, heights: heights) == index)
        }
    }

    @Test func aTapJustBesideTheOuterOneStillCounts() throws {
        let first = layout.flowerSpots(1)[0]
        #expect(layout.flower(at: .init(x: 0, y: first.y - 20), heights: [22]) == 0)
        #expect(layout.flower(at: .init(x: first.x + 40, y: first.y - 20), heights: [22]) == nil)
        #expect(layout.flower(at: .init(x: first.x, y: first.y - 90), heights: [22]) == nil)
        #expect(layout.flower(at: .init(x: first.x, y: first.y), heights: []) == nil)
    }

    @Test("Its note stays on the screen", arguments: [13.0, 200, 394])
    func theNoteFits(x: Double) {
        let origin = layout.note(over: .init(x: x, y: 100), width: 150, height: 50)
        #expect(origin.x >= Space.m && origin.x + 150 <= 402 - Space.m)
        #expect(origin.y + 50 < 100)
    }
}
