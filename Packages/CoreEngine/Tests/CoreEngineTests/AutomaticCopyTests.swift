import Testing
@testable import CoreEngine

struct AutomaticCopyTests {
    /// A copy for each of `days` in January 2027, a session more each day.
    func january(_ days: ClosedRange<Int>, startingAt sessions: Int = 1) -> [AutomaticCopy] {
        days.enumerated().map { AutomaticCopy(day: day(2027, 1, $1), sessions: sessions + $0) }
    }

    /// What is left in the folder after `written` joins `copies`.
    func left(_ copies: [AutomaticCopy], writing written: AutomaticCopy) -> Set<AutomaticCopy> {
        let names = Set(copies + [written]).map(\.name)
        let removed = AutomaticCopy.toRemove(from: names, after: written)
        return Set(names.filter { !removed.contains($0) }.compactMap(AutomaticCopy.init(name:)))
    }

    // MARK: Names

    @Test func aNameHoldsTheDayAndTheSessions() {
        let copy = AutomaticCopy(day: day(2027, 1, 5), sessions: 42)
        #expect(copy.name == "BHealthy-auto-2027-01-05-42-sessions.sqlite")
        #expect(copy.draftName == "BHealthy-auto-2027-01-05-42-sessions.sqlite.part")
        #expect(AutomaticCopy(day: day(2027, 1, 5), sessions: 1).name == "BHealthy-auto-2027-01-05-1-session.sqlite")
    }

    @Test(arguments: [0, 1, 2, 42, 1200]) func aNameReadsBack(sessions: Int) {
        let copy = AutomaticCopy(day: day(2027, 11, 30), sessions: sessions)
        #expect(AutomaticCopy(name: copy.name) == copy)
    }

    @Test(arguments: [
        "BHealthy-backup-2027-01-05.sqlite",
        "BHealthy-auto-2027-01-05-42-sessions 2.sqlite",
        "BHealthy-auto-2027-01-05-42-sessions.sqlite.part",
        "BHealthy-auto-2027-01-05-42-session.sqlite",
        "BHealthy-auto-2027-01-05-1-sessions.sqlite",
        "BHealthy-auto-2027-1-5-42-sessions.sqlite",
        "BHealthy-auto-2027-02-30-42-sessions.sqlite",
        "BHealthy-auto-2027-01-05--42-sessions.sqlite",
        "BHealthy-auto-2027-01-05-+42-sessions.sqlite",
        "BHealthy-auto-2027-01-05-042-sessions.sqlite",
        "BHealthy-auto-2027-01-05-many-sessions.sqlite",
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

    // MARK: Staying

    @Test func tenDaysOfCopiesStay() {
        let copies = january(1...12)
        #expect(left(copies, writing: AutomaticCopy(day: day(2027, 1, 13), sessions: 13))
            == Set(january(4...13, startingAt: 4)))
    }

    @Test func tenOrFewerAllStay() {
        #expect(left(january(1...9), writing: AutomaticCopy(day: day(2027, 1, 10), sessions: 10))
            == Set(january(1...10)))
    }

    /// A weigh-in's copy in the morning, then the workout's.
    @Test func oneCopyADayStays() {
        let morning = AutomaticCopy(day: day(2027, 1, 5), sessions: 41)
        let evening = AutomaticCopy(day: day(2027, 1, 5), sessions: 42)
        #expect(left([morning], writing: evening) == [evening])
    }

    @Test func writingTheSameNameAgainRemovesNothing() {
        let copy = AutomaticCopy(day: day(2027, 1, 5), sessions: 42)
        #expect(AutomaticCopy.toRemove(from: [copy.name], after: copy).isEmpty)
    }

    @Test func theFullestStaysEvenAsTheOldest() {
        let fullest = AutomaticCopy(day: day(2026, 6, 1), sessions: 150)
        let written = AutomaticCopy(day: day(2027, 1, 13), sessions: 13)
        let staying = left([fullest] + january(1...12), writing: written)
        #expect(staying == Set([fullest] + january(4...13, startingAt: 4)))
    }

    @Test func anEmptyInstallCantPushOutAFullFolder() {
        let year = january(1...10, startingAt: 140)
        var folder = Set(year)
        // Two weeks of weigh-ins on a fresh install, one copy a day.
        for dayOfMonth in 11...24 {
            folder = left(Array(folder), writing: AutomaticCopy(day: day(2027, 1, dayOfMonth), sessions: 0))
        }
        #expect(folder.contains(AutomaticCopy(day: day(2027, 1, 10), sessions: 149)))
        #expect(folder.count == 11)
    }

    /// Reinstalled and turned on again the same day, before restoring.
    @Test func anEmptyCopyDoesntReplaceTodaysFullOne() {
        let full = AutomaticCopy(day: day(2027, 1, 5), sessions: 42)
        let empty = AutomaticCopy(day: day(2027, 1, 5), sessions: 0)
        #expect(left([full], writing: empty) == [full, empty])
    }

    @Test func ofEquallyFullCopiesTheNewestStays() {
        let older = AutomaticCopy(day: day(2026, 6, 1), sessions: 50)
        let newer = AutomaticCopy(day: day(2026, 6, 2), sessions: 50)
        let staying = left([older, newer] + january(1...10), writing: AutomaticCopy(day: day(2027, 1, 11), sessions: 11))
        #expect(staying.contains(newer))
        #expect(!staying.contains(older))
    }

    @Test func aCopyWrittenWithTheClockSetBackStays() {
        let written = AutomaticCopy(day: day(2026, 12, 1), sessions: 3)
        #expect(left(january(1...12), writing: written).contains(written))
    }

    @Test func otherFilesAreLeftAlone() {
        let others = ["BHealthy-backup-2027-01-05.sqlite", "notes.txt", "BHealthy-auto-2027-01-01-1-session 2.sqlite", "x.part"]
        let written = AutomaticCopy(day: day(2027, 1, 13), sessions: 13)
        let removed = AutomaticCopy.toRemove(from: others + january(1...12).map(\.name), after: written)
        #expect(removed == january(1...3).map(\.name))
    }

    @Test func aDraftLeftByAFailedCopyGoes() {
        let failed = AutomaticCopy(day: day(2027, 1, 4), sessions: 41)
        let written = AutomaticCopy(day: day(2027, 1, 5), sessions: 42)
        #expect(AutomaticCopy.toRemove(from: [failed.draftName, written.name], after: written) == [failed.draftName])
    }

    // MARK: Offering

    @Test func theFullestCopyIsOffered() {
        let names = january(1...5, startingAt: 40).map(\.name) + ["BHealthy-auto-2027-01-20-0-sessions.sqlite", "notes.txt"]
        #expect(AutomaticCopy.toOffer(from: names, phoneSessions: 0) == AutomaticCopy(day: day(2027, 1, 5), sessions: 44))
    }

    @Test func theNewestOfEquallyFullCopiesIsOffered() {
        let names = [6, 9, 7].map { AutomaticCopy(day: day(2027, 1, $0), sessions: 44).name }
        #expect(AutomaticCopy.toOffer(from: names, phoneSessions: 2)?.day == day(2027, 1, 9))
    }

    @Test func nothingIsOfferedWhenThePhoneHasAsMuch() {
        let names = january(1...5).map(\.name)
        #expect(AutomaticCopy.toOffer(from: names, phoneSessions: 5) == nil)
        #expect(AutomaticCopy.toOffer(from: [], phoneSessions: 0) == nil)
        #expect(AutomaticCopy.toOffer(from: ["BHealthy-auto-2027-01-20-0-sessions.sqlite"], phoneSessions: 0) == nil)
    }
}
