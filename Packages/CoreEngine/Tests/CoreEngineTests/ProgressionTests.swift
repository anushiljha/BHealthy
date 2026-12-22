import Testing
@testable import CoreEngine

struct ProgressionTests {
    let monday = day(2026, 1, 5)
    let pressRange = Target(.reps, IntRange(8, 12))
    let pressFifteen = Target(.reps, IntRange(15))
    let pullUpTarget = Target(.reps, IntRange(6, 10))

    func suggest(
        _ exerciseID: String = "squat",
        target: Target = squatTarget,
        week: String = "normal",
        picked: Bool = false,
        step: Double = 5,
        loadedWith: Exercise.LoadedWith? = nil,
        history: [LoggedSession],
        engine: RulesEngine? = nil
    ) throws -> Suggestion {
        let engine = try engine ?? TestPlan.engine()
        return engine.suggestion(
            for: try engine.exerciseNamed(exerciseID),
            target: target,
            week: try engine.week(week, picked: picked),
            step: step,
            loadedWith: loadedWith,
            history: history
        )
    }

    func sessions(_ exercises: LoggedExercise..., picked: [Bool] = []) -> [LoggedSession] {
        exercises.enumerated().map { index, entry in
            session(
                monday.adding(days: 2 * index),
                picked: index < picked.count ? picked[index] : false,
                exercises: [entry]
            )
        }
    }

    // MARK: - Where the suggestion comes from

    @Test func asksYouToFindAWeightTheFirstTime() throws {
        let suggestion = try suggest(history: [])
        #expect(suggestion == Suggestion(weight: nil, reason: .findWorkingWeight, lastTime: nil))
        #expect(suggestion.startingWeight(after: []) == nil)
    }

    @Test func keepsTheWeightUntilEverySetReachesTheTop() throws {
        let last = logged([(100, 8), (100, 8), (100, 7)])
        let suggestion = try suggest(history: sessions(last))
        #expect(suggestion == Suggestion(weight: 100, reason: .same, lastTime: last))
    }

    @Test func addsTheStepWhenEverySetReachedTheTop() throws {
        let last = logged([(100, 8), (100, 8), (100, 8)])
        #expect(try suggest(history: sessions(last)).weight == 105)
        #expect(try suggest(history: sessions(last)).reason == .addStep)
        #expect(try suggest(step: 2.5, history: sessions(last)).weight == 102.5)
    }

    @Test func needsTheBottomOfThePlannedSets() throws {
        let tooFew = logged([(100, 8), (100, 8)])
        #expect(try suggest(history: sessions(tooFew)).reason == .same)

        let enough = logged(planned: IntRange(2, 3), [(100, 8), (100, 8)])
        #expect(try suggest(history: sessions(enough)).reason == .addStep)
    }

    @Test func takesTheStepOffAnAssistedExercise() throws {
        let last = logged("assisted-pull-up", pullUpTarget, [(40, 10), (40, 10), (40, 10)])
        let suggestion = try suggest("assisted-pull-up", target: pullUpTarget, history: sessions(last))
        #expect(suggestion.weight == 35)

        let nearlyUnassisted = logged("assisted-pull-up", pullUpTarget, [(5, 10), (5, 10), (5, 10)])
        #expect(try suggest("assisted-pull-up", target: pullUpTarget, history: sessions(nearlyUnassisted)).weight == 0)
    }

    @Test func movesAOneNumberTargetOnAt85Percent() throws {
        let topped = logged("db-press", pressFifteen, [(30, 13), (30, 14), (30, 13)])
        #expect(try suggest("db-press", target: pressFifteen, history: sessions(topped)).weight == 35)

        let short = logged("db-press", pressFifteen, [(30, 15), (30, 12), (30, 15)])
        #expect(try suggest("db-press", target: pressFifteen, history: sessions(short)).reason == .same)
    }

    @Test func doesNotCountDropsTowardTheSet() throws {
        let withDrops = LoggedExercise(
            exercise: "squat",
            target: squatTarget,
            plannedSets: IntRange(3),
            sets: [
                LoggedSet(weight: 100, count: 8),
                LoggedSet(weight: 100, count: 8),
                LoggedSet(weight: 100, count: 7, drops: [Drop(weight: 80, count: 4)]),
            ]
        )
        #expect(try suggest(history: sessions(withDrops)).reason == .same)
    }

    // MARK: - Failed sets and deloads

    @Test func holdsTheWeightAfterAFailedSet() throws {
        let failed = logged([(100, 8), (100, 5), (100, 8)])
        #expect(try suggest(history: sessions(failed)) == Suggestion(weight: 100, reason: .same, lastTime: failed))
    }

    @Test func deloadsAfterThePlansFailedSessionsInARow() throws {
        let failed = logged([(100, 8), (100, 5), (100, 8)])
        let suggestion = try suggest(history: sessions(failed, failed))
        #expect(suggestion.weight == 90)
        #expect(suggestion.reason == .deload)
    }

    @Test func restartsTheDeloadCountOnANewWeight() throws {
        let failedAt100 = logged([(100, 8), (100, 5), (100, 8)])
        let failedAt95 = logged([(95, 8), (95, 5), (95, 8)])
        let suggestion = try suggest(history: sessions(failedAt100, failedAt95))
        #expect(suggestion == Suggestion(weight: 95, reason: .same, lastTime: failedAt95))
    }

    @Test func neverLowersAWeightWithoutTheDeloadSetting() throws {
        let noDeload = try TestPlan.engine {
            $0.replacingOccurrences(
                of: #", "deload": { "after_failed_sessions": 2, "percent": 10 }"#,
                with: ""
            )
        }
        #expect(noDeload.program.progression.deload == nil)
        let failed = logged([(100, 8), (100, 5), (100, 8)])
        let suggestion = try suggest(history: sessions(failed, failed, failed), engine: noDeload)
        #expect(suggestion.weight == 100)
        #expect(suggestion.reason == .same)
    }

    // MARK: - Lighter weeks

    @Test func suggestsAboutTenPercentLessInAPickedWeek() throws {
        let last = logged([(100, 8), (100, 8), (100, 8)])
        let suggestion = try suggest(week: "lighter", picked: true, history: sessions(last))
        #expect(suggestion == Suggestion(weight: 90, reason: .lighterWeek, lastTime: last))
    }

    @Test func goesAtLeastOneStepLighter() throws {
        let light = logged([(20, 8), (20, 8), (20, 8)])
        #expect(try suggest(week: "lighter", picked: true, history: sessions(light)).weight == 15)
    }

    @Test func addsHelpOnAnAssistedExerciseInALighterWeek() throws {
        let last = logged("assisted-pull-up", pullUpTarget, [(40, 8), (40, 8), (40, 8)])
        let lighter = try suggest("assisted-pull-up", target: pullUpTarget, week: "lighter", picked: true, history: sessions(last))
        #expect(lighter.weight == 45)

        let little = logged("assisted-pull-up", pullUpTarget, [(20, 8), (20, 8), (20, 8)])
        let atLeastAStep = try suggest("assisted-pull-up", target: pullUpTarget, week: "lighter", picked: true, history: sessions(little))
        #expect(atLeastAStep.weight == 25)
    }

    @Test func keepsBodyweightTheSameInALighterWeek() throws {
        let plank = Target(.seconds, IntRange(30, 45))
        let last = logged("plank", plank, planned: IntRange(2, 3), [(0, 45), (0, 45)])
        let suggestion = try suggest("plank", target: plank, week: "lighter", picked: true, history: sessions(last))
        #expect(suggestion.weight == 0)
        #expect(suggestion.reason == .lighterWeek)
    }

    @Test func skipsPickedWeekSessionsWhenLookingBack() throws {
        let ordinary = logged([(100, 8), (100, 8), (100, 8)])
        let lighter = logged(planned: IntRange(2), [(90, 8), (90, 8)])
        let suggestion = try suggest(history: sessions(ordinary, lighter, picked: [false, true]))
        #expect(suggestion == Suggestion(weight: 105, reason: .addStep, lastTime: ordinary))
    }

    @Test func usesPickedWeekSessionsWhenTheyAreAllThereIs() throws {
        let lighter = logged(planned: IntRange(2), [(90, 7), (90, 7)])
        let suggestion = try suggest(history: sessions(lighter, picked: [true]))
        #expect(suggestion == Suggestion(weight: 90, reason: .same, lastTime: lighter))
    }

    // MARK: - History per exercise and target

    @Test func keepsASeparateHistoryForEachTarget() throws {
        let atRange = logged("db-press", pressRange, [(50, 12), (50, 12), (50, 12)])
        let atFifteen = logged("db-press", pressFifteen, [(30, 12), (30, 12), (30, 12)])
        let suggestion = try suggest("db-press", target: pressFifteen, history: sessions(atFifteen, atRange))
        #expect(suggestion == Suggestion(weight: 30, reason: .same, lastTime: atFifteen))
    }

    @Test func startsANewTargetFromTheLatestWeightWithNoStepAdded() throws {
        let atRange = logged("db-press", pressRange, [(50, 12), (50, 12), (50, 12)])
        let suggestion = try suggest("db-press", target: pressFifteen, history: sessions(atRange))
        #expect(suggestion == Suggestion(weight: 50, reason: .fromOtherTarget, lastTime: atRange))
    }

    @Test func ignoresOtherExercises() throws {
        let other = logged("pulldown", Target(.reps, IntRange(10, 12)), [(120, 12)])
        #expect(try suggest(history: sessions(other)).reason == .findWorkingWeight)
    }

    // MARK: - Plates or a pin

    @Test func oneSideNeverFollowsAFullNumber() throws {
        let pin = logged(with: .pin, [(180, 8), (180, 8), (180, 7)])
        #expect(try suggest(loadedWith: .plates, history: sessions(pin)).reason == .findWorkingWeight)

        let plates = logged(with: .plates, [(90, 8), (90, 8), (90, 8)])
        #expect(try suggest(loadedWith: .plates, history: sessions(pin, plates)).weight == 95)
        // Back on the pin, it picks up from the last session there.
        let back = try suggest(loadedWith: .pin, history: sessions(pin, plates))
        #expect(back == Suggestion(weight: 180, reason: .same, lastTime: pin))
    }

    @Test func thePlanSaysWhatItLoadsWithUntilYouSwitchIt() throws {
        let plates = logged(with: .plates, [(90, 8), (90, 8), (90, 8)])
        #expect(try suggest(history: sessions(plates)).reason == .findWorkingWeight)

        let platePlan = try TestPlan.engine {
            $0.replacingOccurrences(
                of: #""name": "Squat", "load": "total""#, with: #""name": "Squat", "load": "total", "loaded_with": "plates""#
            )
        }
        #expect(try suggest(history: sessions(plates), engine: platePlan).weight == 95)
    }

    @Test func anOlderSessionIsReadTheWayItIsCountedNow() throws {
        let older = logged([(100, 8), (100, 8), (100, 8)])
        for loadedWith in [Exercise.LoadedWith.plates, .pin, .dumbbell] {
            #expect(try suggest(loadedWith: loadedWith, history: sessions(older)).weight == 105)
        }
    }

    @Test func onlyATotalIsCountedOneSide() throws {
        // Added weight is the full number whatever it's made of.
        let target = Target(.seconds, IntRange(30, 45))
        let plates = logged("plank", target, with: .plates, [(25, 30)])
        #expect(try suggest("plank", target: target, loadedWith: .dumbbell, history: sessions(plates)).weight == 25)
        // And a pin and a dumbbell both show all of it.
        let pin = logged(with: .pin, [(50, 7)])
        #expect(try suggest(loadedWith: .dumbbell, history: sessions(pin)).weight == 50)
    }

    @Test func failedSetsOnThePinDontDeloadThePlates() throws {
        let plates = logged(with: .plates, [(90, 5), (90, 5), (90, 5)])
        let pin = logged(with: .pin, [(90, 5), (90, 5), (90, 5)])
        #expect(try suggest(loadedWith: .plates, history: sessions(pin, plates)).reason == .same)
        #expect(try suggest(loadedWith: .plates, history: sessions(plates, pin, plates)).reason == .deload)
    }

    @Test func takesTheWeightMostSetsUsed() throws {
        let startedHeavy = logged([(110, 4), (100, 8), (100, 8)])
        #expect(try suggest(history: sessions(startedHeavy)).weight == 100)

        let tie = logged(planned: IntRange(2), [(95, 7), (100, 7)])
        #expect(try suggest(history: sessions(tie)).weight == 100)
    }

    // MARK: - Bodyweight

    @Test func flagsABodyweightExerciseThatReachedTheTop() throws {
        let plank = Target(.seconds, IntRange(30, 45))
        let topped = logged("plank", plank, planned: IntRange(2, 3), [(0, 45), (0, 45)])
        let suggestion = try suggest("plank", target: plank, history: sessions(topped))
        #expect(suggestion == Suggestion(weight: 0, reason: .topReached, lastTime: topped))

        let notYet = logged("plank", plank, planned: IntRange(2, 3), [(0, 45), (0, 40)])
        #expect(try suggest("plank", target: plank, history: sessions(notYet)).reason == .same)
    }

    // MARK: - Within a session

    @Test func startsEachLaterSetAtTheWeightBeforeIt() {
        let suggestion = Suggestion(weight: 100, reason: .same, lastTime: nil)
        #expect(suggestion.startingWeight(after: []) == 100)
        #expect(suggestion.startingWeight(after: [LoggedSet(weight: 100, count: 5)]) == 100)
        let changed = [LoggedSet(weight: 100, count: 8), LoggedSet(weight: 95, count: 8)]
        #expect(suggestion.startingWeight(after: changed) == 95)
    }

    // MARK: - Rounding

    @Test func roundsToTheStepWithTiesOnTheEasierSide() {
        #expect(Weights.round(46, toStep: 5, tiesUp: false) == 45)
        #expect(Weights.round(48, toStep: 5, tiesUp: false) == 50)
        #expect(Weights.round(47.5, toStep: 5, tiesUp: false) == 45)
        #expect(Weights.round(47.5, toStep: 5, tiesUp: true) == 50)
        #expect(Weights.round(46, toStep: 2.5, tiesUp: false) == 45)
        #expect(Weights.round(46.3, toStep: 0.5, tiesUp: false) == 46.5)
        #expect(Weights.round(-3, toStep: 5, tiesUp: false) == 0)
    }
}
