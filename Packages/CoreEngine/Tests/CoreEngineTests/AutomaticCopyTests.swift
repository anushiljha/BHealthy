import Testing
@testable import CoreEngine

struct AutomaticCopyTests {
    func copy(_ dayOfMonth: Int, _ hour: Int = 18, _ minute: Int = 15, _ second: Int = 2, sessions: Int) throws -> AutomaticCopy {
        AutomaticCopy(
            day: day(2027, 1, dayOfMonth),
            time: try #require(AutomaticCopy.Time(hour: hour, minute: minute, second: second)),
            sessions: sessions
        )
    }

    // MARK: Names

    @Test func aNameHoldsTheDayTheTimeAndTheSessions() throws {
        #expect(try copy(5, sessions: 42).name == "BHealthy-auto-2027-01-05-181502-42-sessions.sqlite")
        #expect(try copy(5, 0, 0, 7, sessions: 1).name == "BHealthy-auto-2027-01-05-000007-1-session.sqlite")
    }

    @Test(arguments: [0, 1, 2, 42, 1200]) func aNameReadsBack(sessions: Int) throws {
        for (hour, minute, second) in [(0, 0, 0), (0, 5, 9), (9, 30, 0), (23, 59, 59)] {
            let made = try copy(30, hour, minute, second, sessions: sessions)
            #expect(AutomaticCopy(name: made.name) == made)
        }
    }

    /// The app deleted after one workout, and another logged the same day.
    @Test func twoLogsWithTheSameDayAndCountHaveTheirOwnNames() throws {
        #expect(try copy(5, 9, 0, 0, sessions: 1).name != copy(5, 18, 0, 0, sessions: 1).name)
    }

    @Test(arguments: [(24, 0, 0), (12, 60, 0), (12, 0, 60), (-1, 0, 0)]) func timesThatDontExist(time: (Int, Int, Int)) {
        #expect(AutomaticCopy.Time(hour: time.0, minute: time.1, second: time.2) == nil)
    }

    @Test(arguments: [
        "BHealthy-backup-2027-01-05.sqlite",
        "BHealthy-auto-2027-01-05-42-sessions.sqlite",
        "BHealthy-auto-2027-01-05-181502-42-sessions 2.sqlite",
        "BHealthy-auto-2027-01-05-181502-42-sessions.sqlite.part",
        "BHealthy-auto-2027-01-05-181502-42-session.sqlite",
        "BHealthy-auto-2027-01-05-181502-1-sessions.sqlite",
        "BHealthy-auto-2027-1-5-181502-42-sessions.sqlite",
        "BHealthy-auto-2027-02-30-181502-42-sessions.sqlite",
        "BHealthy-auto-2027-01-05-251502-42-sessions.sqlite",
        "BHealthy-auto-2027-01-05-91502-42-sessions.sqlite",
        "BHealthy-auto-2027-01-05-+81502-42-sessions.sqlite",
        "BHealthy-auto-2027-01-05--181502-42-sessions.sqlite",
        "BHealthy-auto-2027-01-05-181502-042-sessions.sqlite",
        "BHealthy-auto-2027-01-05-181502-many-sessions.sqlite",
        "BHealthy-auto-.sqlite",
        "holiday.jpg",
        "",
    ]) func otherNamesArentCopies(name: String) {
        #expect(AutomaticCopy(name: name) == nil)
    }

    // MARK: Due

    @Test func theFirstEntryMakesACopyDue() {
        #expect(AutomaticCopy.isDue(newestEntry: 100, sessions: 1, lastCopy: nil))
        // A weigh-in before any session.
        #expect(AutomaticCopy.isDue(newestEntry: 100, sessions: 0, lastCopy: nil))
    }

    @Test func nothingLoggedMakesNoCopyDue() {
        #expect(!AutomaticCopy.isDue(newestEntry: Int?.none, sessions: 0, lastCopy: nil))
        #expect(!AutomaticCopy.isDue(newestEntry: nil, sessions: 0, lastCopy: (at: 100, sessions: 3)))
    }

    @Test func aSessionAfterTheLastCopyMakesOneDue() {
        #expect(AutomaticCopy.isDue(newestEntry: 200, sessions: 4, lastCopy: (at: 100, sessions: 3)))
    }

    @Test func aWeighInAfterTheLastCopyMakesOneDue() {
        #expect(AutomaticCopy.isDue(newestEntry: 200, sessions: 3, lastCopy: (at: 100, sessions: 3)))
    }

    @Test func nothingNewNeedsNoCopy() {
        #expect(!AutomaticCopy.isDue(newestEntry: 90, sessions: 3, lastCopy: (at: 100, sessions: 3)))
        // One session was deleted since.
        #expect(!AutomaticCopy.isDue(newestEntry: 90, sessions: 2, lastCopy: (at: 100, sessions: 3)))
    }

    /// A copy that fails leaves the last one that worked in place, so the
    /// next look finds it due again.
    @Test func afterAFailureACopyIsStillDue() {
        let lastThatWorked = (at: 100, sessions: 3)
        #expect(AutomaticCopy.isDue(newestEntry: 200, sessions: 4, lastCopy: lastThatWorked))
        #expect(AutomaticCopy.isDue(newestEntry: 200, sessions: 4, lastCopy: lastThatWorked))
        #expect(!AutomaticCopy.isDue(newestEntry: 200, sessions: 4, lastCopy: (at: 210, sessions: 4)))
    }

    /// Last set at 180, a weigh-in's copy at 200, finished the next day as of
    /// 180: the times alone would miss it.
    @Test func aSessionFinishedLateMakesACopyDue() {
        #expect(AutomaticCopy.isDue(newestEntry: 190, sessions: 4, lastCopy: (at: 200, sessions: 3)))
    }

    // MARK: Offering

    @Test func theFullestCopyIsOffered() throws {
        let fullest = try copy(5, sessions: 44)
        let names = try [copy(4, sessions: 43), fullest, copy(20, sessions: 0)].map(\.name) + ["notes.txt"]
        #expect(AutomaticCopy.toOffer(from: names, phoneSessions: 0) == fullest)
    }

    @Test func theNewestOfEquallyFullCopiesIsOffered() throws {
        let newest = try copy(9, 20, 0, 0, sessions: 44)
        let names = try [copy(6, 23, 0, 0, sessions: 44), newest, copy(9, 8, 0, 0, sessions: 44)].map(\.name)
        #expect(AutomaticCopy.toOffer(from: names, phoneSessions: 2) == newest)
    }

    @Test func nothingIsOfferedWhenThePhoneHasAsMuch() throws {
        #expect(try AutomaticCopy.toOffer(from: [copy(5, sessions: 5).name], phoneSessions: 5) == nil)
        #expect(try AutomaticCopy.toOffer(from: [copy(5, sessions: 0).name], phoneSessions: 0) == nil)
        #expect(AutomaticCopy.toOffer(from: [], phoneSessions: 0) == nil)
    }
}
