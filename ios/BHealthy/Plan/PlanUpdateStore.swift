import CoreEngine
import Foundation
import Observation
import Persistence

/// Automatic plan updates: looks at the address for a newer plan, puts it to
/// use, and says so in one line. What to do with a file is the engine's call.
@Observable
final class PlanUpdateStore {
    enum Notice {
        case updated(PlanChanges?)
        case needsLook(PlanStore.Review)
        case refused(PlanStore.Refusal)
    }

    /// The line above the tab bar.
    private(set) var notice: Notice?
    private(set) var isChecking = false
    /// The sheet the address is given on is open.
    var isSettingUp = false
    /// The address typed last, so a second try doesn't mean typing it again.
    private(set) var lastTyped = ""
    /// What Turn on or Check now came to, for the sheet they're on.
    private(set) var problem: String?
    private(set) var outcome: String?
    /// A review or a list of problems that waits for that sheet to close.
    private(set) var pending: Notice?
    /// A file is picked by hand instead, once that sheet has closed.
    private var picksFileNext = false

    private let database: AppDatabase?
    private let plans: PlanStore
    private let today: TodayStore
    /// The file the notice is about, and those closed since the app started.
    private var noticeDigest: String?
    private var closedDigests: Set<String> = []

    init(database: AppDatabase?, plans: PlanStore, today: TodayStore) {
        self.database = database
        self.plans = plans
        self.today = today
    }

    /// The address and its last check; nil while updates are off.
    var source: PlanSource? {
        today.snapshot?.settings.planSource
    }

    // MARK: Looking

    /// Looks for a newer plan. Unless it was asked for by hand, a check that
    /// gets nowhere says nothing: the plan in use is still there.
    func check(byHand: Bool = false) async {
        guard let database, plans.status == .ready, !isChecking else { return }
        isChecking = true
        defer { isChecking = false }
        clearMessages()
        if today.snapshot == nil { await today.refresh() }
        guard let source, let url = URL(string: source.address) else { return }

        let file: PlanDownload.File
        do {
            file = try await PlanDownload.read(url)
        } catch {
            if byHand { problem = error.sentence }
            return
        }
        // Turned off, or pointed elsewhere, while it was reading.
        guard self.source?.address == source.address else { return }

        let seen = PlanSource(address: source.address, checkedAt: .now, digest: nil)
        let used = PlanSource(address: source.address, checkedAt: seen.checkedAt, digest: file.digest)
        do {
            switch weigh(file, isLastUsed: file.digest == source.digest) {
            case .nothing:
                try await database.setPlanSource(used)
                // A file that needed a look, or had a mistake, was put right.
                if case .updated = notice {} else { notice = nil }
                outcome = "Nothing new."
            case .wait:
                try await database.setPlanSource(seen)
                outcome = "A new plan can't start partway through a session, so it waits until yours is finished."
            case .use(let plan, let changes):
                try await plans.save(plan, from: used)
                show(.updated(changes), for: file.digest)
                outcome = Self.line(for: .updated(changes))
            case .ask(let plan, let changes, let questions):
                try await database.setPlanSource(seen)
                let review = PlanStore.Review(plan: plan, changes: changes, isUnchanged: false, questions: questions, source: used)
                offer(.needsLook(review), for: file.digest, byHand: byHand)
            case .refuse(let rejection):
                try await database.setPlanSource(seen)
                let refusal = PlanStore.Refusal(rejection: rejection, isPublished: true)
                offer(.refused(refusal), for: file.digest, byHand: byHand)
            }
        } catch PlanImportError.sessionOpen {
            // Started while the file was on its way. It's found again after.
            return
        } catch {
            problem = "The new plan couldn't be saved: \(error.localizedDescription)"
        }
        await today.refresh()
    }

    /// Reads the file at the address typed. Updates turn on once a file has
    /// been read from it and, if that's a different plan, once you use it.
    func turnOn(_ typed: String) async {
        guard let database, !isChecking else { return }
        isChecking = true
        defer { isChecking = false }
        startOver()
        lastTyped = typed
        guard let url = PrivateAddress.url(from: typed) else {
            problem = "That isn't an https address, such as https://computer.example.net/plan.json."
            return
        }
        do {
            let file = try await PlanDownload.read(url)
            let source = PlanSource(address: url.absoluteString, checkedAt: .now, digest: file.digest)
            switch weigh(file, isLastUsed: false) {
            case .nothing:
                try await database.setPlanSource(source)
                await today.refresh()
                outcome = "It's on. The plan there is the one you already use."
            case .wait:
                problem = "Finish the session that's open first: a plan can't change partway through one."
            case .use(let plan, let changes):
                pending = .needsLook(PlanStore.Review(plan: plan, changes: changes, isUnchanged: false, source: source))
            case .ask(let plan, let changes, let questions):
                pending = .needsLook(PlanStore.Review(
                    plan: plan, changes: changes, isUnchanged: false, questions: questions, source: source
                ))
            case .refuse(let rejection):
                pending = .refused(PlanStore.Refusal(rejection: rejection, isPublished: true))
            }
        } catch let error as PlanDownload.Problem {
            problem = error.sentence
        } catch {
            problem = "The address couldn't be saved: \(error.localizedDescription)"
        }
    }

    /// Forgets the address and keeps the plan.
    func turnOff() async {
        guard let database else { return }
        clearMessages()
        do {
            try await database.setPlanSource(nil)
            notice = nil
            await today.refresh()
        } catch {
            problem = "Updates couldn't be turned off: \(error.localizedDescription)"
        }
    }

    private func weigh(_ file: PlanDownload.File, isLastUsed: Bool) -> PlanUpdate {
        var inUse: PlanInUse?
        if let stored = plans.stored, let program = plans.program {
            inUse = PlanInUse(document: stored.document, program: program, phase: today.phase(in: program))
        }
        return .weigh(file.result, isLastUsed: isLastUsed, inUse: inUse, isSessionOpen: today.snapshot?.open != nil)
    }

    // MARK: Saying so

    var noticeLine: String? {
        notice.map(Self.line)
    }

    private func show(_ notice: Notice, for digest: String) {
        guard !closedDigests.contains(digest) else { return }
        self.notice = notice
        noticeDigest = digest
    }

    /// Asked for by hand, it opens as soon as the address sheet has gone.
    /// Otherwise it's a line to tap.
    private func offer(_ found: Notice, for digest: String, byHand: Bool) {
        if byHand {
            pending = found
        } else {
            show(found, for: digest)
        }
    }

    /// Hides the line. A plan that still needs something says so again when
    /// the app next starts.
    func closeNotice() {
        if let noticeDigest { closedDigests.insert(noticeDigest) }
        notice = nil
    }

    func openNotice() {
        guard let notice else { return }
        closeNotice()
        present(notice)
    }

    /// Closes the address sheet and opens Files.
    func chooseFile() {
        picksFileNext = true
        isSettingUp = false
    }

    /// Shows what the address sheet found, or opens Files, once that sheet has gone.
    func presentPending() {
        if picksFileNext {
            picksFileNext = false
            plans.isPickingFile = true
            return
        }
        guard let pending else { return }
        self.pending = nil
        present(pending)
    }

    /// Forgets what the last look came to, even one that ended after its sheet
    /// was closed.
    func startOver() {
        clearMessages()
        pending = nil
    }

    private func clearMessages() {
        problem = nil
        outcome = nil
    }

    private func present(_ notice: Notice) {
        switch notice {
        case .updated(let changes): plans.updated = PlanStore.Updated(changes: changes)
        case .needsLook(let review): plans.review = review
        case .refused(let refusal): plans.refusal = refusal
        }
    }

    /// "Plan updated · 1 added, 1 dropped", or the workout that changed when
    /// every exercise stayed.
    private static func line(for notice: Notice) -> String {
        switch notice {
        case .needsLook:
            return "Your new plan needs a look"
        case .refused(let refusal):
            return refusal.rejection.reason == .needsNewerApp
                ? "Your new plan needs a newer BHealthy" : "Your new plan has a mistake in it"
        case .updated(let changes):
            guard let changes else { return "Plan updated" }
            let counts = [(changes.added.count, "added"), (changes.dropped.count, "dropped"), (changes.renamed.count, "renamed")]
            var parts = counts.filter { $0.0 > 0 }.map { "\($0.0) \($0.1)" }
            let workouts = changes.changedWorkouts + changes.droppedWorkouts
            if parts.isEmpty, let first = workouts.first {
                parts = [workouts.count == 1 ? "\(first) changed" : "\(workouts.count) workouts changed"]
            }
            if parts.isEmpty, changes.changesWalkRun { parts = ["walk-runs changed"] }
            if parts.isEmpty, changes.changesRoutine { parts = ["home routine changed"] }
            return parts.isEmpty ? "Plan updated" : "Plan updated · \(parts.joined(separator: ", "))"
        }
    }
}
