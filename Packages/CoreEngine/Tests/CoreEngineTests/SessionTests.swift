import Testing
@testable import CoreEngine

struct SetOrderTests {
    @Test func aSupersetAlternatesRoundByRound() {
        let order = RulesEngine.setOrder(plannedSets: [[2, 2]])
        #expect(order.map(\.description) == ["A1 set 1", "A2 set 1", "A1 set 2", "A2 set 2"])
    }

    @Test func aSlotWithFewerSetsDropsOutOfLaterRounds() {
        let order = RulesEngine.setOrder(plannedSets: [[3, 2], [1]])
        #expect(order.map(\.description) == [
            "A1 set 1", "A2 set 1", "A1 set 2", "A2 set 2", "A1 set 3", "B1 set 1",
        ])
    }

    @Test func anEmptyBlockLaysOutNothing() {
        #expect(RulesEngine.setOrder(plannedSets: [[], [2]]).map(\.description) == ["B1 set 1", "B1 set 2"])
    }
}

struct SetStartTests {
    let target = Target(.reps, IntRange(6, 8))

    func suggestion(_ weight: Double?, lastTime sets: [(Double, Int)]?) -> Suggestion {
        Suggestion(
            weight: weight,
            reason: weight == nil ? .findWorkingWeight : .same,
            lastTime: sets.map { logged($0) }
        )
    }

    @Test func theFirstSetOpensAtTheSuggestionAndLastTimesCount() {
        let start = RulesEngine.start(
            setNumber: 1, suggestion: suggestion(105, lastTime: [(100, 8), (100, 7)]), earlier: [], target: target
        )
        #expect(start == SetStart(weight: 105, count: 8, lastTime: LoggedSet(weight: 100, count: 8)))
    }

    @Test func laterSetsFollowTheSetBefore() {
        let start = RulesEngine.start(
            setNumber: 2,
            suggestion: suggestion(105, lastTime: [(100, 8), (100, 7)]),
            earlier: [LoggedSet(weight: 110, count: 6)],
            target: target
        )
        #expect(start.weight == 110)
        #expect(start.count == 7)
        #expect(start.lastTime == LoggedSet(weight: 100, count: 7))
    }

    @Test func aSetLastTimeDidntHaveTakesTheCountBefore() {
        let start = RulesEngine.start(
            setNumber: 3,
            suggestion: suggestion(100, lastTime: [(100, 8), (100, 7)]),
            earlier: [LoggedSet(weight: 100, count: 8), LoggedSet(weight: 100, count: 6)],
            target: target
        )
        #expect(start == SetStart(weight: 100, count: 6, lastTime: nil))
    }

    @Test func aFirstTimeOpensAtZeroAndTheBottomOfTheTarget() {
        let start = RulesEngine.start(setNumber: 1, suggestion: suggestion(nil, lastTime: nil), earlier: [], target: target)
        #expect(start == SetStart(weight: 0, count: 6, lastTime: nil))
    }
}

struct SetResultTests {
    let range = Target(.reps, IntRange(8, 12))

    func result(
        _ weight: Double, _ count: Int,
        target: Target? = nil, load: Exercise.Load = .total, last: (Double, Int)?
    ) -> SetResult {
        RulesEngine.result(
            weight: weight, count: count, target: target ?? range, load: load,
            lastTime: last.map { LoggedSet(weight: $0.0, count: $0.1) }
        )
    }

    @Test func aFailedSetSaysSoWhateverTheWeight() {
        #expect(result(200, 7, last: (185, 8)) == .failed(below: 8))
        #expect(!result(200, 7, last: (185, 8)).beatsLastTime)
    }

    @Test func oneNumberFailsBelowEightyPercent() {
        let fifteen = Target(.reps, IntRange(15))
        #expect(result(50, 11, target: fifteen, last: (50, 15)) == .failed(below: 12))
        #expect(result(50, 13, target: fifteen, last: (50, 12)) == .topOfRange(moreReps: 1))
    }

    @Test func aChangeOfWeightComesBeforeReps() {
        #expect(result(190, 8, last: (185, 10)) == .harder(byPounds: 5))
        #expect(result(180, 12, last: (185, 10)) == .easier(byPounds: 5))
        #expect(result(190, 8, last: (185, 10)).beatsLastTime)
    }

    @Test func onAnAssistMachineLessWeightIsHarder() {
        #expect(result(40, 8, load: .assistance, last: (50, 8)) == .harder(byPounds: 10))
        #expect(result(60, 8, load: .assistance, last: (50, 8)) == .easier(byPounds: 10))
    }

    @Test func theSameWeightComparesReps() {
        #expect(result(185, 12, last: (185, 11)) == .topOfRange(moreReps: 1))
        #expect(result(185, 10, last: (185, 9)) == .moreReps(1))
        #expect(result(185, 10, last: (185, 10)) == .ties)
        #expect(result(185, 9, last: (185, 11)) == .fewerReps(2))
        #expect(result(185, 12, last: (185, 12)) == .ties)
    }

    @Test func halfPoundsCount() {
        #expect(result(227.5, 10, last: (225, 10)) == .harder(byPounds: 2.5))
    }

    @Test func withNothingToCompareItSaysFirstTime() {
        #expect(result(100, 9, last: nil) == .firstTime)
        #expect(result(100, 12, last: nil) == .firstTimeAtTop)
        #expect(!result(100, 12, last: nil).beatsLastTime)
    }
}

struct DropStartTests {
    @Test func aDropOpensAboutAFifthLighterOnTheStep() {
        #expect(RulesEngine.dropStart(after: 100, step: 5, load: .total) == 80)
        #expect(RulesEngine.dropStart(after: 227.5, step: 2.5, load: .total) == 182.5)
    }

    @Test func aDropIsAtLeastOneStepLighterAndNeverBelowZero() {
        #expect(RulesEngine.dropStart(after: 10, step: 5, load: .perHand) == 5)
        #expect(RulesEngine.dropStart(after: 2.5, step: 5, load: .perHand) == 0)
    }

    @Test func onAnAssistMachineADropAddsHelp() {
        #expect(RulesEngine.dropStart(after: 50, step: 5, load: .assistance) == 60)
    }
}

struct VolumeTests {
    @Test func weightTimesCountWhereTheWeightIsWhatYouMove() {
        #expect(Exercise.Load.total.volume(weight: 185, count: 8) == 1480)
        #expect(Exercise.Load.perHand.volume(weight: 50, count: 10) == 500)
        #expect(Exercise.Load.total.volume(weight: 0, count: 10) == 10)
    }

    @Test func theCountAloneOnBodyweightAndAssistMachines() {
        #expect(Exercise.Load.bodyweight.volume(weight: 25, count: 10) == 10)
        #expect(Exercise.Load.assistance.volume(weight: 60, count: 8) == 8)
    }
}

struct RestClockTests {
    let clock = RestClock(window: IntRange(30, 45))

    @Test func itsPhasesFollowTheWindow() {
        #expect(clock.phase(after: 0) == .resting)
        #expect(clock.phase(after: 29.9) == .resting)
        #expect(clock.phase(after: 30) == .okToGo)
        #expect(clock.phase(after: 44.9) == .okToGo)
        #expect(clock.phase(after: 45) == .go)
    }

    @Test func itCountsDownToTheTop() {
        #expect(clock.secondsLeft(after: 0) == 45)
        #expect(clock.secondsLeft(after: 0.2) == 45)
        #expect(clock.secondsLeft(after: 44.5) == 1)
        #expect(clock.secondsLeft(after: 45) == 0)
        #expect(clock.secondsLeft(after: 47.5) == 0)
    }

    @Test func itSaysHowLongEachPhaseLasts() {
        #expect(clock.untilNextPhase(after: 0) == 30)
        #expect(clock.untilNextPhase(after: 29.5) == 0.5)
        #expect(clock.untilNextPhase(after: 30) == 15)
        #expect(clock.untilNextPhase(after: 45) == nil)
        #expect(clock.untilNextPhase(after: 3600) == nil)
    }

    @Test func theRingDrainsToEmptyAtTheTop() {
        #expect(clock.remainingFraction(after: 0) == 1)
        #expect(abs(clock.remainingFraction(after: 22.5) - 0.5) < 1e-9)
        #expect(clock.remainingFraction(after: 60) == 0)
    }

    @Test func aOneNumberRestIsFineToEndOnlyAtItsEnd() {
        let fixed = RestClock(window: IntRange(60))
        #expect(fixed.phase(after: 59) == .resting)
        #expect(fixed.phase(after: 60) == .go)
        #expect(fixed.untilNextPhase(after: 0) == 60)
    }
}
