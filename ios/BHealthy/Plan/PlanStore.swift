import CoreEngine
import Foundation
import Observation
import Persistence

/// The plan in use, and the steps of importing a new one. The screens read it
/// from the environment.
@Observable
final class PlanStore {
    enum Status: Equatable {
        case loading
        case ready
        /// The database couldn't be opened or read.
        case failed(String)
    }

    /// A file that passed the check, waiting for Use this plan.
    struct Review: Identifiable {
        let id = UUID()
        let plan: CheckedPlan
        /// What it changes about the plan in use; nil for a first plan.
        let changes: PlanChanges?
        /// The same file as the plan in use.
        let isUnchanged: Bool
        /// Why a published plan wasn't put to use by itself.
        var questions: [PlanUpdate.Question] = []
        /// Where it came from, saved with it; nil for a file picked by hand.
        var source: PlanSource?
    }

    /// A file that failed the check. Nothing was saved.
    struct Refusal: Identifiable {
        let id = UUID()
        let rejection: PlanRejection
        /// It was found at the address rather than picked in Files.
        var isPublished = false
    }

    /// A plan that was put to use by itself.
    struct Updated: Identifiable {
        let id = UUID()
        let changes: PlanChanges?
    }

    private(set) var status: Status = .loading
    private(set) var stored: StoredPlan?
    private(set) var program: Program?

    /// Files is open to pick a plan.
    var isPickingFile = false
    var review: Review?
    var refusal: Refusal?
    var updated: Updated?
    /// Why the last Use this plan didn't save, in a sentence.
    var saveError: String?

    private let database: AppDatabase?

    init(database: AppDatabase?) {
        self.database = database
    }

    var hasPlan: Bool {
        program != nil
    }

    func load() async {
        guard let database else {
            status = .failed("BHealthy couldn't open its data on this phone.")
            return
        }
        do {
            // Read again after a restore, which can bring a different plan, or none.
            if let stored = try await database.currentPlan() {
                program = try Program.decode(from: Data(stored.document.utf8))
                self.stored = stored
            } else {
                program = nil
                stored = nil
            }
            status = .ready
        } catch {
            status = .failed("BHealthy couldn't read its saved plan: \(error.localizedDescription)")
        }
    }

    /// Checks a file picked in Files, off the main thread.
    func check(fileAt url: URL) async {
        let result = await Task.detached(priority: .userInitiated) {
            Self.readAndCheck(url, isPickedFile: true)
        }.value
        present(result)
    }

    /// Checks the sample that ships inside the app.
    func checkSample() async {
        guard let url = Bundle.main.url(forResource: "sample-plan", withExtension: "json") else {
            present(.failure(Self.unreadable("the sample plan is missing from the app")))
            return
        }
        let result = await Task.detached(priority: .userInitiated) {
            Self.readAndCheck(url, isPickedFile: false)
        }.value
        present(result)
    }

    /// Saves the reviewed plan as the plan in use.
    func use(_ review: Review) async {
        do {
            try await save(review.plan, from: review.source)
            saveError = nil
            self.review = nil
        } catch PlanImportError.sessionOpen {
            saveError = "Finish the session that's open first: a plan can't change partway through one."
        } catch {
            saveError = "This plan couldn't be saved: \(error.localizedDescription)"
        }
    }

    /// Puts a checked plan to use, with where it came from if that was the
    /// address.
    func save(_ plan: CheckedPlan, from source: PlanSource?) async throws {
        guard let database else { return }
        stored = try await database.importPlan(plan, at: .now, from: source)
        program = plan.program
    }

    private func present(_ result: Result<CheckedPlan, PlanRejection>) {
        saveError = nil
        switch result {
        case .success(let plan):
            review = Review(
                plan: plan,
                changes: program.map { PlanChanges(from: $0, to: plan.program) },
                isUnchanged: stored?.document == plan.document
            )
        case .failure(let rejection):
            refusal = Refusal(rejection: rejection)
        }
    }

    /// Reads a plan file and checks it. A picked file sits outside the app,
    /// so it's opened through the access Files granted for it.
    nonisolated private static func readAndCheck(_ url: URL, isPickedFile: Bool) -> Result<CheckedPlan, PlanRejection> {
        let granted = isPickedFile && url.startAccessingSecurityScopedResource()
        defer {
            if granted { url.stopAccessingSecurityScopedResource() }
        }
        // A file far over the limit is turned away before it's read.
        if let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize,
           let refusal = PlanCheck.refusal(forSize: size) {
            return .failure(refusal)
        }
        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch {
            return .failure(unreadable(error.localizedDescription))
        }
        do {
            return .success(try PlanCheck.check(data))
        } catch {
            return .failure(error)
        }
    }

    nonisolated private static func unreadable(_ reason: String) -> PlanRejection {
        PlanRejection(reason: .problems, problems: [
            PlanProblem(place: "The file", message: "couldn't be opened: \(reason)", jsonPath: "$"),
        ])
    }
}
