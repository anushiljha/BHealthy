/// When Today reminds you to back up.
///
/// A free install stops opening after 7 days, and deleting the app loses
/// what it holds, so a week is the line: more than 7 days since the last
/// backup earns the reminder. Before the first backup the week counts from
/// the first session, so a new log isn't nagged on its first day.
///
/// With automatic copies working, only losing the phone loses the log, so the
/// week becomes 30 days.
public enum BackupReminder: Equatable, Sendable {
    /// The last backup was this many days ago.
    case lastBackup(daysAgo: Int)
    /// Nothing has been backed up yet.
    case never

    /// More days than this without a backup earn the reminder.
    public static let days = 7
    /// The same, while automatic copies are on and up to date.
    public static let daysWithCopies = 30

    /// The reminder due on `today`, or nil when none is.
    ///
    /// - Parameters:
    ///   - lastBackup: The last one that left the phone. An automatic copy
    ///     doesn't count.
    ///   - copiesWork: Automatic copies are on, and the last one didn't fail.
    public static func due(
        lastBackup: Day?, firstSession: Day?, today: Day, copiesWork: Bool = false
    ) -> BackupReminder? {
        let days = copiesWork ? daysWithCopies : days
        if let lastBackup {
            let age = lastBackup.days(until: today)
            return age > days ? .lastBackup(daysAgo: age) : nil
        }
        guard let firstSession, firstSession.days(until: today) > days else { return nil }
        return .never
    }
}
