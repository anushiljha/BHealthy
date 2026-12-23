/// A copy of the log the app saves by itself, in a folder outside the app
/// (docs/specs/automatic-backups.md).
///
/// The file's name holds everything these rules need, so the app can pick a
/// copy without opening each one, and so can you, in Files.
public struct AutomaticCopy: Hashable, Sendable {
    /// The day it was made.
    public let day: Day
    /// The finished sessions inside it.
    public let sessions: Int

    /// How many days of copies stay.
    public static let daysKept = 10

    private static let prefix = "BHealthy-auto-"
    private static let suffix = ".sqlite"
    private static let draftSuffix = ".part"

    public init(day: Day, sessions: Int) {
        self.day = day
        self.sessions = sessions
    }

    // MARK: Its name

    /// "BHealthy-auto-2027-01-05-42-sessions.sqlite"
    public var name: String {
        "\(Self.prefix)\(day)-\(sessions)-\(sessions == 1 ? "session" : "sessions")\(Self.suffix)"
    }

    /// The name it's written under until it has been checked, so a
    /// half-written file never carries a real name.
    public var draftName: String { name + Self.draftSuffix }

    /// Reads a name back. Nil for any other file, which the app then leaves
    /// alone, even one that comes close, such as "… 2.sqlite", which Files
    /// makes when you duplicate a copy.
    public init?(name: String) {
        guard name.hasPrefix(Self.prefix) else { return nil }
        let parts = name.dropFirst(Self.prefix.count).split(separator: "-", omittingEmptySubsequences: false)
        guard parts.count == 5,
              let year = Int(parts[0]), let month = Int(parts[1]), let dayOfMonth = Int(parts[2]),
              let day = Day(year: year, month: month, day: dayOfMonth),
              let sessions = Int(parts[3]), sessions >= 0
        else { return nil }
        self.init(day: day, sessions: sessions)
        // Whatever the parts allowed, only the exact name counts.
        guard self.name == name else { return nil }
    }

    private static func isDraft(_ name: String) -> Bool {
        name.hasSuffix(draftSuffix) && AutomaticCopy(name: String(name.dropLast(draftSuffix.count))) != nil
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
    ///   - lastCopy: When the last copy that worked was started, and the
    ///     sessions in it. Nil before the first.
    public static func isDue<Moment: Comparable>(
        newestEntry: Moment?, sessions: Int, lastCopy: (at: Moment, sessions: Int)?
    ) -> Bool {
        guard let newestEntry else { return false }
        guard let lastCopy else { return true }
        return newestEntry > lastCopy.at || sessions > lastCopy.sessions
    }

    // MARK: Which ones stay

    /// The files to remove once `written` is safely in the folder.
    ///
    /// One copy a day stays, for the newest ten days, and always the fullest,
    /// so an empty install can't push out a year of training. Files with any
    /// other name are never listed. Copies are made one at a time, so a draft
    /// still here was left by one that failed, and goes too.
    public static func toRemove(from names: [String], after written: AutomaticCopy) -> [String] {
        let copies = Set(names.compactMap(AutomaticCopy.init(name:))).union([written])
        let onePerDay = Dictionary(grouping: copies, by: \.day).compactMap { day, copies in
            day == written.day ? written : fullest(of: copies)
        }
        var staying = Set(onePerDay.sorted { $0.day > $1.day }.prefix(daysKept))
        // Kept by name: a clock set back can date it before the newest ten.
        staying.insert(written)
        if let fullest = fullest(of: copies) { staying.insert(fullest) }

        return names.filter { name in
            guard let copy = AutomaticCopy(name: name) else { return isDraft(name) }
            return !staying.contains(copy)
        }
    }

    // MARK: Which one to offer

    /// The copy to offer after a folder is picked: the fullest, if it holds
    /// more sessions than the phone. Nil when the phone has as many or more.
    public static func toOffer(from names: [String], phoneSessions: Int) -> AutomaticCopy? {
        guard let fullest = fullest(of: names.compactMap(AutomaticCopy.init(name:))),
              fullest.sessions > phoneSessions else { return nil }
        return fullest
    }

    /// The one with the most sessions, and the newest of those when several
    /// are equal, since it has more weigh-ins.
    private static func fullest(of copies: some Sequence<AutomaticCopy>) -> AutomaticCopy? {
        copies.max { ($0.sessions, $0.day) < ($1.sessions, $1.day) }
    }
}
