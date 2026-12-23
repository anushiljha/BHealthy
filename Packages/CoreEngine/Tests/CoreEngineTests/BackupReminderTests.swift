import Testing
@testable import CoreEngine

struct BackupReminderTests {
    let today = day(2027, 1, 20)

    @Test func aWeekOldBackupIsStillFresh() {
        #expect(BackupReminder.due(lastBackup: day(2027, 1, 13), firstSession: day(2026, 12, 1), today: today) == nil)
    }

    @Test func eightDaysEarnsTheReminder() {
        #expect(BackupReminder.due(lastBackup: day(2027, 1, 12), firstSession: day(2026, 12, 1), today: today)
            == .lastBackup(daysAgo: 8))
    }

    @Test func aBackupTodayNeedsNothing() {
        #expect(BackupReminder.due(lastBackup: today, firstSession: day(2026, 12, 1), today: today) == nil)
    }

    /// A clock set back can put the last backup after today.
    @Test func aBackupDatedLaterNeedsNothing() {
        #expect(BackupReminder.due(lastBackup: day(2027, 1, 25), firstSession: nil, today: today) == nil)
    }

    @Test func withNoBackupTheWeekCountsFromTheFirstSession() {
        #expect(BackupReminder.due(lastBackup: nil, firstSession: day(2027, 1, 13), today: today) == nil)
        #expect(BackupReminder.due(lastBackup: nil, firstSession: day(2027, 1, 12), today: today) == .never)
    }

    @Test func nothingLoggedNeedsNothing() {
        #expect(BackupReminder.due(lastBackup: nil, firstSession: nil, today: today) == nil)
    }

    @Test func workingCopiesMakeTheWeekThirtyDays() {
        func due(lastBackup: Day?, firstSession: Day? = day(2026, 11, 1)) -> BackupReminder? {
            BackupReminder.due(lastBackup: lastBackup, firstSession: firstSession, today: today, copiesWork: true)
        }
        #expect(due(lastBackup: day(2026, 12, 21)) == nil)
        #expect(due(lastBackup: day(2026, 12, 20)) == .lastBackup(daysAgo: 31))
        #expect(due(lastBackup: nil, firstSession: day(2026, 12, 21)) == nil)
        #expect(due(lastBackup: nil, firstSession: day(2026, 12, 20)) == .never)
    }
}
