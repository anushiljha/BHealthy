import Testing
@testable import CoreEngine

/// 2026-01-05 is a Monday.
private let monday = day(2026, 1, 5)
private let pullUpTarget = Target(.reps, IntRange(6, 10))

/// Squats on plates, `side` pounds a side, a set of 7 unless it says.
private func plates(_ offset: Int, _ side: Double, reps: Int = 7) -> LoggedSession {
    session(monday.adding(days: offset), exercises: [logged(with: .plates, [(side, reps)])])
}

private func pullUps(_ offset: Int, help: Double, reps: Int = 6) -> LoggedSession {
    session(monday.adding(days: offset), exercises: [logged("assisted-pull-up", pullUpTarget, with: .pin, [(help, reps)])])
}

struct LaurelTests {
    @Test func theFirstPlateASideIsWornUntilSunday() throws {
        let engine = try TestPlan.engine()
        let history = [plates(0, 25), plates(7, 45)]
        let laurel = Laurel(first: .plateASide, exercise: "squat", day: monday.adding(days: 7))
        #expect(engine.laurel(history: history, today: monday.adding(days: 7)) == laurel)
        #expect(engine.laurel(history: history, today: monday.adding(days: 13)) == laurel)
        #expect(engine.laurel(history: history, today: monday.adding(days: 14)) == nil)
        #expect(engine.laurel(history: [], today: monday) == nil)
    }

    @Test func itComesOnceWhateverTheLift() throws {
        let engine = try TestPlan.engine()
        let other = session(monday.adding(days: 14), exercises: [
            logged("pulldown", Target(.reps, IntRange(10, 12)), with: .plates, [(90, 10)]),
        ])
        let history = [plates(0, 25), plates(7, 45), other, plates(21, 90)]
        for offset in [14, 20, 21] {
            #expect(engine.laurel(history: history, today: monday.adding(days: offset)) == nil)
        }
    }

    @Test func aFirstDayAlreadyThereIsntAFirst() throws {
        let engine = try TestPlan.engine()
        #expect(engine.laurel(history: [plates(0, 45)], today: monday) == nil)
        #expect(engine.laurel(history: [plates(0, 45), plates(2, 25), plates(4, 50)], today: monday.adding(days: 4)) == nil)
        // Finding the weight set by set on one day is still a first day.
        let finding = session(monday, exercises: [logged(with: .plates, [(25, 8), (45, 7)])])
        #expect(engine.laurel(history: [finding], today: monday) == nil)
    }

    @Test func onlyPlatesCountAndOnlyWithARep() throws {
        let engine = try TestPlan.engine()
        let pin = session(monday.adding(days: 2), exercises: [logged(with: .pin, [(90, 8)])])
        #expect(engine.laurel(history: [plates(0, 25), pin], today: monday.adding(days: 2)) == nil)
        // A lift the plan has since dropped still says it was plates.
        let gone = session(monday.adding(days: 2), exercises: [logged("front-squat", squatTarget, with: .plates, [(45, 3)])])
        #expect(engine.laurel(history: [plates(0, 25), gone], today: monday.adding(days: 2))?.exercise == "front-squat")
        #expect(engine.laurel(history: [plates(0, 25), plates(2, 45, reps: 0)], today: monday.adding(days: 2)) == nil)
        // Without a note of its own, a session is read as the plan loads the lift.
        let loaded = try TestPlan.engine {
            $0.replacing(#""name": "Squat", "load": "total""#, with: #""name": "Squat", "load": "total", "loaded_with": "plates""#)
                .replacing(#""spec_version": "1.0""#, with: #""spec_version": "1.2""#)
        }
        let unmarked = [25.0, 45].enumerated().map { index, side in
            session(monday.adding(days: index * 2), exercises: [logged([(side, 7)])])
        }
        #expect(loaded.laurel(history: unmarked, today: monday.adding(days: 2))?.first == .plateASide)
        #expect(engine.laurel(history: unmarked, today: monday.adding(days: 2)) == nil)
    }

    @Test func theHelpTurnedOffIsAFirstToo() throws {
        let engine = try TestPlan.engine()
        let history = [pullUps(0, help: 60), pullUps(2, help: 10), pullUps(4, help: 0, reps: 1)]
        #expect(engine.laurel(history: history, today: monday.adding(days: 3)) == nil)
        #expect(engine.laurel(history: history, today: monday.adding(days: 5))
            == Laurel(first: .noHelp, exercise: "assisted-pull-up", day: monday.adding(days: 4)))
        #expect(engine.laurel(history: [pullUps(0, help: 0)], today: monday) == nil)
    }

    @Test func theLaterOfTwoInAWeekShows() throws {
        let engine = try TestPlan.engine()
        let history = [plates(0, 25), pullUps(0, help: 20), pullUps(7, help: 0), plates(9, 45)]
        #expect(engine.laurel(history: history, today: monday.adding(days: 8))?.first == .noHelp)
        #expect(engine.laurel(history: history, today: monday.adding(days: 9))?.first == .plateASide)
    }
}
