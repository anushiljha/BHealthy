import CoreEngine
import Foundation
import Observation
import Persistence

/// Exporting a backup and restoring one. Today's Back up now, the You tab and
/// automatic backups share it, so all read the same date of the last backup.
@Observable
final class BackupStore {
    /// A copy waiting in the share sheet.
    struct Export {
        let url: URL
        let madeAt: Date
    }

    /// A backup that passed the checks, beside what the phone holds now.
    struct Review: Identifiable {
        let id = UUID()
        let backup: CheckedBackup
        let phone: BackupContents
    }

    /// A file that can't be restored. Nothing changed. Made by the check off
    /// the main thread, so it belongs to no actor.
    nonisolated struct Refusal: Identifiable, Error {
        let id = UUID()
        let title: String
        let message: String
    }

    /// When the last backup left the phone.
    private(set) var lastBackupAt: Date?
    /// Set while the share sheet is open.
    private(set) var export: Export?
    /// Files is open to pick a backup.
    var isPickingFile = false
    var review: Review?
    var refusal: Refusal?
    /// An export or a check is under way.
    private(set) var isBusy = false
    /// Why the last export or restore failed, in a sentence.
    var problem: String?

    private let database: AppDatabase?

    init(database: AppDatabase?) {
        self.database = database
    }

    func load() async {
        lastBackupAt = try? await database?.settings().lastBackupAt
    }

    // MARK: Export

    /// Writes a copy of the database, then opens the share sheet with it.
    func exportBackup() async {
        guard let database, !isBusy, export == nil else { return }
        isBusy = true
        defer { isBusy = false }
        let madeAt = Date.now
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("Backup", isDirectory: true)
        // "BHealthy-backup-2027-01-05.sqlite"
        let url = folder.appendingPathComponent("BHealthy-backup-\(Day.on(madeAt)).sqlite")
        do {
            // The last export's copy goes now, not when its share sheet
            // closed, since some places it was sent may still be reading it.
            try? FileManager.default.removeItem(at: folder)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try await database.exportBackup(to: url, at: madeAt)
            export = Export(url: url, madeAt: madeAt)
            problem = nil
        } catch {
            problem = "The backup couldn't be made: \(error.localizedDescription)"
        }
    }

    /// The share sheet closed. Only a copy that went somewhere counts as the
    /// last backup; cancelling leaves the date as it was.
    func finishExport(sent: Bool) {
        guard let export else { return }
        self.export = nil
        guard sent else { return }
        Task {
            do {
                try await recordBackup(at: export.madeAt)
            } catch {
                problem = "The backup was sent, but its date didn't save: \(error.localizedDescription)"
            }
        }
    }

    /// Notes that a backup made at `date` left the phone, by hand or by itself.
    func recordBackup(at date: Date) async throws {
        try await database?.recordBackup(at: date)
        lastBackupAt = date
    }

    // MARK: Restore

    /// Checks a file picked in Files, then opens the review or says why not.
    func check(fileAt url: URL) async {
        guard !isBusy else { return }
        isBusy = true
        defer { isBusy = false }
        switch await review(of: url) {
        case .success(let review): self.review = review
        case .failure(let refusal): self.refusal = refusal
        }
    }

    /// Copies the backup at `url`, checks the copy off the main thread, and
    /// sets it beside what's on the phone.
    func review(of url: URL) async -> Result<Review, Refusal> {
        let checked = await Task.detached(priority: .userInitiated) {
            Self.copyAndCheck(url)
        }.value
        switch checked {
        case .success(let backup):
            do {
                guard let database else { throw CocoaError(.fileNoSuchFile) }
                return .success(Review(backup: backup, phone: try await database.contents()))
            } catch {
                backup.discard()
                return .failure(Refusal(
                    title: "This phone couldn't be read",
                    message: "BHealthy couldn't read what's on it now: \(error.localizedDescription) Nothing changed."
                ))
            }
        case .failure(let refusal):
            return .failure(refusal)
        }
    }

    /// Replaces everything with the reviewed backup. Returns whether it did;
    /// the screens read everything again after.
    func restore(_ review: Review) async -> Bool {
        guard let database else { return false }
        do {
            try await database.restore(review.backup)
            lastBackupAt = review.backup.contents.lastBackupAt
            problem = nil
            self.review = nil
            return true
        } catch {
            problem = "The backup couldn't be restored, so nothing changed: \(error.localizedDescription)"
            return false
        }
    }

    /// The picked file sits outside the app, so it's read through the access
    /// Files granted, into a working copy the checks may change.
    nonisolated private static func copyAndCheck(_ url: URL) -> Result<CheckedBackup, Refusal> {
        let granted = url.startAccessingSecurityScopedResource()
        defer {
            if granted { url.stopAccessingSecurityScopedResource() }
        }
        let fileManager = FileManager.default
        let copy = fileManager.temporaryDirectory.appendingPathComponent("Restore-\(UUID().uuidString).sqlite")
        do {
            try fileManager.copyItem(at: url, to: copy)
        } catch {
            return .failure(Refusal(
                title: "This file couldn't be opened",
                message: "\(error.localizedDescription) Nothing changed."
            ))
        }
        do {
            return .success(try CheckedBackup.check(copyAt: copy))
        } catch {
            try? fileManager.removeItem(at: copy)
            return .failure(refusal(error as? BackupRefusal ?? .damaged))
        }
    }

    nonisolated private static func refusal(_ reason: BackupRefusal) -> Refusal {
        switch reason {
        case .notABackup:
            Refusal(title: "This isn't a BHealthy backup",
                    message: "Pick a file that Export backup made, such as BHealthy-backup-2027-01-05.sqlite. Nothing changed.")
        case .damaged:
            Refusal(title: "This backup is damaged",
                    message: "SQLite found problems inside it, so it can't be restored. Nothing changed. An earlier backup may still be whole.")
        case .needsNewerApp:
            Refusal(title: "This backup needs a newer BHealthy",
                    message: "A later version of the app made it. Install that version, then restore it. Nothing changed.")
        }
    }
}
