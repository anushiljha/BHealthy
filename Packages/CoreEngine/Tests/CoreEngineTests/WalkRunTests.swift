import Foundation
import Testing
@testable import CoreEngine

/// Three stages of two, two and one round, with a minute's walking at both ends.
private enum Runs {
    static let plan: WalkRun = {
        let json = """
        { "warmupSeconds": 60, "cooldownSeconds": 60, "runsPerStage": 2, "stages": [
          { "id": "one", "rounds": 2, "jogSeconds": 30, "walkSeconds": 60 },
          { "id": "two", "rounds": 2, "jogSeconds": 90, "walkSeconds": 60 },
          { "id": "three", "rounds": 1, "jogSeconds": 600 } ],
          "cues": { "jog": "Slow enough to talk." } }
        """
        guard let plan = try? JSONDecoder().decode(WalkRun.self, from: Data(json.utf8)) else {
            preconditionFailure("The test's running plan doesn't read.")
        }
        return plan
    }()

    static let one = plan.stages[0], two = plan.stages[1], three = plan.stages[2]

    /// A run on January `date`, with all its jogging done unless `jogged` says less.
    static func run(_ date: Int, _ stage: RunStage, _ feel: RunFeel? = .manageable, jogged: Int? = nil) -> LoggedRun {
        LoggedRun(day: day(2027, 1, date), stage: stage, joggedSeconds: jogged ?? stage.jogging, feel: feel)
    }

    static func next(_ history: LoggedRun..., on date: Int = 20) -> NextRun {
        plan.nextRun(after: history, on: day(2027, 1, date))
    }
}

@Suite("The next run")
struct NextRunTests {
    @Test func aPlanStartsAtItsFirstStage() {
        let next = Runs.next()
        #expect(next.index == 0)
        #expect(next.stage == Runs.one)
        #expect(next.number == 1)
        #expect(next.caution == nil)
    }

    @Test func aStageIsDoneItsNumberOfTimesBeforeTheNext() {
        let second = Runs.next(Runs.run(1, Runs.one))
        #expect(second.index == 0 && second.number == 2)
        let third = Runs.next(Runs.run(1, Runs.one), Runs.run(4, Runs.one))
        #expect(third.index == 1 && third.number == 1)
    }

    @Test(arguments: [RunFeel.hard, nil])
    func onlyAManageableRunMovesYouUp(feel: RunFeel?) {
        let next = Runs.next(Runs.run(1, Runs.one), Runs.run(4, Runs.one, feel))
        #expect(next.index == 0 && next.number == 3)
        let after = Runs.next(Runs.run(1, Runs.one), Runs.run(4, Runs.one, feel), Runs.run(7, Runs.one))
        #expect(after.index == 1)
    }

    @Test func aRunCutShortCountsForNothing() {
        let next = Runs.next(Runs.run(1, Runs.one), Runs.run(4, Runs.one, jogged: 59))
        #expect(next.index == 0 && next.number == 2)
    }

    @Test func aRunThatHurtGoesBackOneAndStartsItAgain() {
        let climb = [Runs.run(1, Runs.one), Runs.run(3, Runs.one)]
        let back = Runs.plan.nextRun(after: climb + [Runs.run(5, Runs.two, .hurt)], on: day(2027, 1, 20))
        #expect(back.index == 0 && back.number == 1)
        let again = Runs.plan.nextRun(
            after: climb + [Runs.run(5, Runs.two, .hurt), Runs.run(9, Runs.one)], on: day(2027, 1, 20)
        )
        #expect(again.index == 0 && again.number == 2)
        #expect(Runs.next(Runs.run(1, Runs.one, .hurt)).index == 0)
    }

    @Test func anEasyDayLosesNothing() {
        let next = Runs.next(
            Runs.run(1, Runs.one), Runs.run(3, Runs.one), Runs.run(5, Runs.two), Runs.run(7, Runs.one)
        )
        #expect(next.index == 1 && next.number == 2)
    }

    @Test func theLastStageRepeats() {
        let next = Runs.next(Runs.run(1, Runs.three), Runs.run(3, Runs.three), Runs.run(5, Runs.three))
        #expect(next.index == 2 && next.number == 4)
    }

    @Test func aStageTheNewPlanDroppedFallsBackByItsJogging() {
        #expect(Runs.next(Runs.run(1, RunStage(id: "gone", rounds: 3, jogSeconds: 80, walkSeconds: 60))).index == 1)
        #expect(Runs.next(Runs.run(1, RunStage(id: "gone", rounds: 1, jogSeconds: 20))).index == 0)
    }

    @Test func aStagePickedByHandKeepsItsOwnCountAndStaysInThePlan() {
        let history = [Runs.run(1, Runs.one)]
        let today = day(2027, 1, 20)
        #expect(Runs.plan.run(at: 0, after: history, on: today).number == 2)
        #expect(Runs.plan.run(at: 1, after: history, on: today).number == 1)
        #expect(Runs.plan.run(at: 9, after: history, on: today).index == 2)
        #expect(Runs.plan.run(at: -1, after: history, on: today).index == 0)
    }

    @Test func daysBetweenRuns() {
        #expect(Runs.next(Runs.run(10, Runs.one), on: 10).caution == .ranToday)
        #expect(Runs.next(Runs.run(10, Runs.one), on: 11).caution == .ranYesterday)
        #expect(Runs.next(Runs.run(10, Runs.one), on: 12).caution == nil)
        #expect(Runs.next(Runs.run(10, Runs.one, .hurt), on: 12).caution == .stillHealing)
        #expect(Runs.next(Runs.run(10, Runs.one, .hurt), on: 13).caution == nil)
        #expect(Runs.next(Runs.run(10, Runs.one), on: 9).caution == nil)
    }
}

@Suite("A run's clock")
struct RunClockTests {
    /// Warm-up to 60, jog to 90, walk to 150, jog to 180, walk to 240, cool-down to 300.
    let timeline = Runs.plan.timeline(for: Runs.one)

    @Test func aStageIsLaidOutEndToEnd() {
        #expect(timeline.parts.map(\.kind) == [.warmup, .jog, .walk, .jog, .walk, .cooldown])
        #expect(timeline.parts.map(\.start) == [0, 60, 90, 150, 180, 240])
        #expect(timeline.parts.map(\.round) == [nil, 1, 1, 2, 2, nil])
        #expect(timeline.seconds == 300)
    }

    @Test func aPartThatTakesNoTimeIsLeftOut() {
        let bare = RunTimeline(stage: Runs.three, warmupSeconds: 0, cooldownSeconds: 0)
        #expect(bare.parts.map(\.kind) == [.jog])
        #expect(bare.seconds == 600)
    }

    @Test func aPartEndsWhereTheNextStarts() {
        #expect(timeline.index(at: 0) == 0)
        #expect(timeline.index(at: 59.9) == 0)
        #expect(timeline.index(at: 60) == 1)
        #expect(timeline.index(at: 300) == nil)
    }

    @Test func itKeepsTimeHoweverLongTheAppWasAsleep() {
        let clock = RunClock(startingAt: 1000)
        #expect(clock.position(at: 1100, in: timeline) == 100)
        #expect(clock.position(at: 9999, in: timeline) == 300)
        #expect(!clock.isOver(at: 1299, in: timeline))
        #expect(clock.isOver(at: 1300, in: timeline))
        #expect(clock.end(of: timeline) == 1300)
        // A clock set back never runs backward past the start.
        #expect(clock.position(at: 900, in: timeline) == 0)
    }

    @Test func aPauseStopsItAndResumeGoesOnFromThere() {
        var clock = RunClock(startingAt: 1000)
        clock.pause(at: 1070, in: timeline)
        #expect(clock.isPaused)
        #expect(clock.position(at: 5000, in: timeline) == 70)
        #expect(clock.end(of: timeline) == nil)
        #expect(clock.changes(at: 5000, in: timeline).isEmpty)
        clock.resume(at: 5000)
        #expect(clock.position(at: 5010, in: timeline) == 80)
        #expect(clock.elapsed(at: 5010, in: timeline) == 80)
        // Resuming twice doesn't lose the time since the first.
        clock.resume(at: 5010)
        #expect(clock.position(at: 5010, in: timeline) == 80)
    }

    @Test(arguments: 0..<6)
    func aSkipGoesToTheNextPart(index: Int) {
        let part = timeline.parts[index]
        var clock = RunClock(startingAt: 0)
        let middle = Double(part.start) + 10
        clock.skipPart(at: middle, in: timeline)
        #expect(clock.position(at: middle, in: timeline) == Double(part.end))
        #expect(clock.isOver(at: middle, in: timeline) == (index == 5))
        #expect(clock.elapsed(at: middle, in: timeline) == middle)
        #expect(!clock.isPaused)
    }

    @Test func aSkipWhilePausedStaysPaused() {
        var clock = RunClock(startingAt: 0)
        clock.pause(at: 10, in: timeline)
        clock.skipPart(at: 50, in: timeline)
        #expect(clock.isPaused)
        #expect(clock.position(at: 99, in: timeline) == 60)
    }

    @Test func skippedJoggingIsntCounted() {
        var clock = RunClock(startingAt: 0)
        #expect(clock.jogged(at: 30, in: timeline) == [0, 0])
        #expect(clock.jogged(at: 75, in: timeline) == [15, 0])
        #expect(clock.jogged(at: 300, in: timeline) == [30, 30])
        clock.skipPart(at: 70, in: timeline)
        #expect(clock.jogged(at: 70, in: timeline) == [10, 0])
        // 20 s were jumped over, so the end comes 20 s sooner.
        #expect(clock.jogged(at: 280, in: timeline) == [10, 30])
        #expect(clock.isOver(at: 280, in: timeline))
        #expect(clock.elapsed(at: 280, in: timeline) == 280)
    }

    @Test func theChangesAheadAreTheAlertsToSet() {
        var clock = RunClock(startingAt: 0)
        let all = clock.changes(at: 0, in: timeline)
        #expect(all.map(\.after) == [60, 90, 150, 180, 240, 300])
        #expect(all.map(\.part?.kind) == [.jog, .walk, .jog, .walk, .cooldown, nil])
        clock.skipPart(at: 100, in: timeline)
        #expect(clock.changes(at: 100, in: timeline).map(\.after) == [30, 90, 150])
        #expect(clock.changes(at: 400, in: timeline).isEmpty)
    }

    @Test func itSurvivesBeingStored() throws {
        var clock = RunClock(startingAt: 1000)
        clock.skipPart(at: 1010, in: timeline)
        clock.pause(at: 1040, in: timeline)
        let back = try JSONDecoder().decode(RunClock.self, from: JSONEncoder().encode(clock))
        #expect(back == clock)
    }

    @Test func onlyWrittenCuesAreShown() {
        #expect(Runs.plan.cue(for: .jog) == "Slow enough to talk.")
        #expect(Runs.plan.cue(for: .walk) == nil)
    }
}
