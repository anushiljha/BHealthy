import CoreEngine
import Foundation
import Observation
import Persistence

/// Automatic backups: a copy of the log on your own computer after a workout or
/// a weigh-in (docs/specs/automatic-backups.md). When a copy is due, what it's
/// called and which one to offer are the engine's calls.
@Observable
final class AutomaticBackupStore {
    /// The last copy that arrived.
    struct LastCopy: Codable {
        /// When it was started, so a weigh-in saved while it was on its way
        /// still counts as newer.
        let at: Date
        /// The finished sessions in it.
        let sessions: Int
    }

    /// What this install remembers. It's kept in the preferences, since a
    /// restore replaces the whole database and must not switch backups off.
    struct Setup: Codable {
        let address: URL
        var last: LastCopy
        /// Why the last try came to nothing; nil once a copy arrives.
        var problem: BackupComputer.Problem?
    }

    /// A copy on the computer with more sessions than the phone.
    struct Offer {
        let computer: BackupComputer
        let copy: AutomaticCopy
        let phoneSessions: Int
    }

    /// Nil while automatic backups are off.
    private(set) var setup: Setup?
    /// The sheet they're set up on is open.
    var isSettingUp = false
    private(set) var offer: Offer?
    /// The offered copy, checked, beside what the phone holds.
    var review: BackupStore.Review?
    /// What Turn on or a restore came to, for the sheet.
    private(set) var problem: String?
    /// What to say when a backup was looked for and none was there.
    private(set) var note: String?
    /// One thing happens at a time: a copy, or a step on the sheet.
    private(set) var isBusy = false
    private(set) var isSending = false
    /// Something was saved while another copy was on its way.
    private var looksAgain = false

    private let database: AppDatabase?
    private let backup: BackupStore
    private let plans: PlanStore
    private let today: TodayStore

    private static let key = "automaticBackups"

    init(database: AppDatabase?, backup: BackupStore, plans: PlanStore, today: TodayStore) {
        self.database = database
        self.backup = backup
        self.plans = plans
        self.today = today
        setup = UserDefaults.standard.data(forKey: Self.key).flatMap { try? JSONDecoder().decode(Setup.self, from: $0) }
    }

    /// Whether a finished workout is still only on the phone, after a try that
    /// came to nothing. While the first try is under way there's nothing to say.
    func isWaiting(for finished: [StoredSession]) -> Bool {
        guard let setup, setup.problem != nil else { return false }
        return AutomaticCopy.isDue(
            newestEntry: finished.compactMap(\.finishedAt).max(), sessions: finished.count,
            lastCopy: (setup.last.at, setup.last.sessions)
        )
    }

    // MARK: Sending

    /// Sends a copy if the phone holds something the last one doesn't. Cheap
    /// when it doesn't, so it's asked after everything that could make one due.
    func sendIfDue() async {
        guard setup != nil else { return }
        guard !isBusy else {
            looksAgain = true
            return
        }
        await work {
            guard let last = setup?.last, let log = try? await database?.logState(),
                  AutomaticCopy.isDue(
                      newestEntry: log.newestEntry, sessions: log.sessions, lastCopy: (last.at, last.sessions)
                  )
            else { return }
            await sendNext()
        }
    }

    /// Sends one whether or not it's due.
    func backUpNow() async {
        await work { await sendNext() }
    }

    /// One more copy to the address in use, and how it went.
    private func sendNext() async {
        guard let address = setup?.address, let computer = BackupComputer(address: address) else { return }
        do {
            let last = try await sendCopy(to: computer)
            keep(Setup(address: address, last: last), insteadOf: address)
        } catch {
            guard var tried = setup else { return }
            tried.problem = error
            keep(tried, insteadOf: address)
        }
    }

    /// Makes a copy, checks it, sends it, and deletes the phone's.
    private func sendCopy(to computer: BackupComputer) async throws(BackupComputer.Problem) -> LastCopy {
        guard let database else { throw .notSaved }
        isSending = true
        let time = BackgroundTime(for: "Backup")
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("AutomaticCopy", isDirectory: true)
        defer {
            try? FileManager.default.removeItem(at: folder)
            time.end()
            isSending = false
        }
        let madeAt = Date.now
        let file = folder.appendingPathComponent("copy.sqlite")
        let sessions: Int
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try await database.exportBackup(to: file, at: madeAt)
            sessions = try await AppDatabase.contents(ofExportAt: file).sessions
        } catch {
            throw .notSaved
        }
        try await computer.send(file, as: AutomaticCopy(madeAt: madeAt, sessions: sessions).name)
        // It left the phone, so it counts as a backup like any other. If the
        // date doesn't save, the next copy sets it.
        try? await backup.recordBackup(at: madeAt)
        return LastCopy(at: madeAt, sessions: sessions)
    }

    // MARK: On and off

    /// Looks at the copies already there. A fuller log than the phone's is
    /// offered before anything is sent; otherwise the first copy goes at once.
    func turnOn(_ typed: String) async {
        await work {
            clearMessages()
            guard let database, let url = PrivateAddress.url(from: typed), let computer = BackupComputer(address: url) else {
                problem = "That isn't an https address, such as https://computer.example.net/backups/."
                return
            }
            do {
                let names = try await computer.copies()
                let phone = try await database.logState().sessions
                if let copy = AutomaticCopy.toOffer(from: names, phoneSessions: phone) {
                    offer = Offer(computer: computer, copy: copy, phoneSessions: phone)
                } else {
                    await start(with: computer)
                    if setup != nil, !plans.hasPlan {
                        note = "There were no workouts there to bring back. Yours are copied there from now on."
                    }
                }
            } catch let found as BackupComputer.Problem {
                problem = Self.explained(found)
            } catch {
                problem = "BHealthy couldn't read what's on this phone: \(error.localizedDescription)"
            }
        }
    }

    /// Not now: starts sending from what's on the phone. The copy that was
    /// offered stays on the computer.
    func declineOffer() async {
        await work {
            guard let computer = offer?.computer else { return }
            problem = nil
            await start(with: computer)
        }
    }

    /// Sends the first copy. The address is kept only once that has arrived, so
    /// backups are never on with an address that doesn't work.
    private func start(with computer: BackupComputer, lead: String = "") async {
        do {
            let last = try await sendCopy(to: computer)
            keep(Setup(address: computer.address, last: last))
            offer = nil
        } catch {
            problem = lead + Self.explained(error)
        }
    }

    /// Forgets the address. The copies stay on the computer.
    func turnOff() {
        clearMessages()
        keep(nil)
    }

    func clearMessages() {
        problem = nil
        note = nil
        offer = nil
    }

    // MARK: Getting it back

    /// Reads the offered copy and opens the same review a file by hand gets.
    func reviewOffer() async {
        await work {
            guard let offer else { return }
            problem = nil
            let file = FileManager.default.temporaryDirectory.appendingPathComponent("Offered-\(UUID().uuidString).sqlite")
            defer { try? FileManager.default.removeItem(at: file) }
            do {
                try await offer.computer.read(offer.copy.name, into: file)
            } catch BackupComputer.Problem.noAnswer {
                problem = Self.explained(.noAnswer)
                return
            } catch {
                problem = "That copy couldn't be read. It's still on your computer."
                return
            }
            switch await backup.review(of: file) {
            case .success(let review): self.review = review
            case .failure(let refusal): problem = "\(refusal.title). \(refusal.message)"
            }
        }
    }

    /// Replaces what's on the phone with the reviewed copy, and turns automatic
    /// backups on: one address does both.
    func restore(_ review: BackupStore.Review) async {
        await work {
            guard let computer = offer?.computer, await backup.restore(review) else { return }
            self.review = nil
            offer = nil
            // Everything changed underneath: read it all again.
            await plans.load()
            await today.refresh()
            await start(with: computer, lead: "Everything is back, but automatic backups aren't on yet. ")
        }
    }

    // MARK: Helpers

    /// Runs one step at a time, then looks at what was saved meanwhile.
    private func work(_ step: () async -> Void) async {
        guard !isBusy else { return }
        isBusy = true
        await step()
        isBusy = false
        if looksAgain {
            looksAgain = false
            await sendIfDue()
        }
    }

    /// Remembers `setup`. With `address`, only if that's still the one in use:
    /// backups can be turned off while a copy is on its way.
    private func keep(_ setup: Setup?, insteadOf address: URL? = nil) {
        if let address, self.setup?.address != address { return }
        self.setup = setup
        UserDefaults.standard.set(setup.flatMap { try? JSONEncoder().encode($0) }, forKey: Self.key)
    }

    static func explained(_ problem: BackupComputer.Problem) -> String {
        ["\(problem.sentence).", problem.hint].compactMap(\.self).joined(separator: " ")
    }
}

extension AutomaticCopy {
    /// A copy started at `date`, on the phone's own clock.
    init(madeAt date: Date, sessions: Int, calendar: Calendar = .current) {
        let parts = calendar.dateComponents([.hour, .minute, .second], from: date)
        guard let hour = parts.hour, let minute = parts.minute, let second = parts.second,
              let time = Time(hour: hour, minute: minute, second: second)
        else { preconditionFailure("The clock gave a time that doesn't exist.") }
        self.init(day: .on(date, calendar: calendar), time: time, sessions: sessions)
    }
}
