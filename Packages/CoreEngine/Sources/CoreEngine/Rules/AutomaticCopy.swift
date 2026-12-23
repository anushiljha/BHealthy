/// A copy of the log the app sends to your own computer
/// (docs/specs/automatic-backups.md).
///
/// The file's name holds everything these rules need, so the app can pick a
/// copy without opening each one, and so can you.
public struct AutomaticCopy: Hashable, Sendable {
    /// A clock time, in whole seconds.
    public struct Time: Hashable, Comparable, Sendable {
        let secondOfDay: Int

        /// Nil for a time that doesn't exist, such as 24:00:00.
        public init?(hour: Int, minute: Int, second: Int) {
            guard (0..<24).contains(hour), (0..<60).contains(minute), (0..<60).contains(second) else { return nil }
            secondOfDay = (hour * 60 + minute) * 60 + second
        }

        public static func < (lhs: Time, rhs: Time) -> Bool { lhs.secondOfDay < rhs.secondOfDay }

        /// "181502"
        var digits: String {
            [secondOfDay / 3600, secondOfDay / 60 % 60, secondOfDay % 60]
                .map { $0 < 10 ? "0\($0)" : "\($0)" }.joined()
        }
    }

    /// The day it was made.
    public let day: Day
    /// When that day. Two logs can share a day and a count, if the app was
    /// deleted in between, and the time keeps their copies apart.
    public let time: Time
    /// The finished sessions inside it.
    public let sessions: Int

    private static let prefix = "BHealthy-auto-"
    private static let suffix = ".sqlite"

    public init(day: Day, time: Time, sessions: Int) {
        self.day = day
        self.time = time
        self.sessions = sessions
    }

    // MARK: Its name

    /// "BHealthy-auto-2027-01-05-181502-42-sessions.sqlite". The computer
    /// accepts no other form (tools/receive_backups.py).
    public var name: String {
        "\(Self.prefix)\(day)-\(time.digits)-\(sessions)-\(sessions == 1 ? "session" : "sessions")\(Self.suffix)"
    }

    /// Reads a name back. Nil for any other file, even one that comes close.
    public init?(name: String) {
        guard name.hasPrefix(Self.prefix) else { return nil }
        let parts = name.dropFirst(Self.prefix.count).split(separator: "-", omittingEmptySubsequences: false)
        guard parts.count == 6,
              let year = Int(parts[0]), let month = Int(parts[1]), let dayOfMonth = Int(parts[2]),
              let day = Day(year: year, month: month, day: dayOfMonth),
              let clock = Int(parts[3]),
              let time = Time(hour: clock / 10_000, minute: clock / 100 % 100, second: clock % 100),
              let sessions = Int(parts[4]), sessions >= 0
        else { return nil }
        self.init(day: day, time: time, sessions: sessions)
        // Whatever the parts allowed, only the exact name counts.
        guard self.name == name else { return nil }
    }

    // MARK: When one is due

    /// Whether the phone holds something the last copy doesn't.
    ///
    /// Only the order of the two times matters, so they come in as any
    /// ordered value, and the engine stays free of clocks.
    ///
    /// The count catches what the times miss. A session left open is finished
    /// the next day at the time of its last set, which can be earlier than a
    /// copy that a weigh-in made that same evening.
    ///
    /// - Parameters:
    ///   - newestEntry: When the newest finished session or weigh-in was
    ///     saved. Nil when there are none.
    ///   - sessions: The finished sessions on the phone.
    ///   - lastCopy: When the last copy that arrived was started, and the
    ///     sessions in it. Nil before the first.
    public static func isDue<Moment: Comparable>(
        newestEntry: Moment?, sessions: Int, lastCopy: (at: Moment, sessions: Int)?
    ) -> Bool {
        guard let newestEntry else { return false }
        guard let lastCopy else { return true }
        return newestEntry > lastCopy.at || sessions > lastCopy.sessions
    }

    // MARK: Which one to offer

    /// The copy to offer once the computer has listed them: the one with the
    /// most sessions, if that's more than the phone holds, and the newest of
    /// those when several are equal, since it has more weigh-ins. Nil when the
    /// phone has as many or more.
    public static func toOffer(from names: [String], phoneSessions: Int) -> AutomaticCopy? {
        names.compactMap(AutomaticCopy.init(name:))
            .filter { $0.sessions > phoneSessions }
            .max { ($0.sessions, $0.day, $0.time) < ($1.sessions, $1.day, $1.time) }
    }
}
