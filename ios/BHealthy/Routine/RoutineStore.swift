import CoreEngine
import Foundation
import Observation
import Persistence

/// The home routine (docs/specs/home-routine.md): the one under way, and saving and
/// removing one. The last one done is in `TodayStore`'s snapshot.
@Observable
final class RoutineStore {
    /// A routine that isn't finished yet, kept in the preferences until it is.
    struct UnderWay: Codable, Equatable {
        let startedAt: Date
        /// When a move was last passed.
        var changedAt: Date
        var run: RoutineRun
    }

    private(set) var underWay: UnderWay?
    /// The routine's screen is up.
    var isOpen = false
    /// Why the last save failed, in a sentence.
    private(set) var problem: String?
    private var isSaving = false

    private let database: AppDatabase?
    private let plans: PlanStore
    private let today: TodayStore

    private static let key = "routineUnderWay"

    init(database: AppDatabase?, plans: PlanStore, today: TodayStore) {
        self.database = database
        self.plans = plans
        self.today = today
        underWay = UserDefaults.standard.data(forKey: Self.key)
            .flatMap { try? JSONDecoder().decode(UnderWay.self, from: $0) }
    }

    /// The one done today, if there is one.
    var doneToday: StoredRoutine? {
        today.snapshot?.lastRoutine.flatMap { $0.day == today.today ? $0 : nil }
    }

    /// Opens on the move you were at, on what you did today, or on the first move.
    func open() {
        guard let routine = plans.program?.routine else { return }
        problem = nil
        isOpen = true
        if let old = underWay, Day.on(old.startedAt) != Day.on(.now) || old.run.moves != routine.moves.count {
            // From another day, or another version of the routine: what was done of it
            // counts for the day it was done.
            Task {
                await finish()
                if underWay == nil, doneToday == nil { start() }
            }
        } else if underWay == nil, doneToday == nil {
            start()
        }
    }

    func start() {
        guard let routine = plans.program?.routine else { return }
        keep(UnderWay(startedAt: .now, changedAt: .now, run: RoutineRun(moves: routine.moves.count)))
    }

    /// Closes the screen. A routine with nothing done yet is forgotten.
    func close() {
        isOpen = false
        if underWay?.run.done == 0 { keep(nil) }
    }

    /// Goes on from the move on the card, done or passed over.
    func pass(done: Bool) async {
        guard var now = underWay else { return }
        now.run.pass(done: done)
        now.changedAt = .now
        keep(now)
        if now.run.move == nil { await finish() }
    }

    func skipRest() async {
        guard var now = underWay else { return }
        now.run.skipRest()
        keep(now)
        await finish()
    }

    /// Saves what was done, or forgets it when that's nothing.
    func finish() async {
        guard let run = underWay, !isSaving else { return }
        guard run.run.done > 0 else {
            close()
            return
        }
        guard let database else { return }
        isSaving = true
        defer { isSaving = false }
        do {
            try await database.saveRoutine(
                on: Day.on(run.startedAt), moves: run.run.moves, done: run.run.done,
                startedAt: run.startedAt, finishedAt: run.changedAt, at: .now
            )
            problem = nil
            await today.refresh()
            keep(nil)
        } catch {
            problem = "The routine didn't save: \(error.localizedDescription)"
        }
    }

    func remove(_ id: Int64) async {
        guard let database else { return }
        do {
            try await database.removeRoutine(id)
            problem = nil
            await today.refresh()
            isOpen = false
        } catch {
            problem = "That didn't save: \(error.localizedDescription)"
        }
    }

    private func keep(_ run: UnderWay?) {
        underWay = run
        UserDefaults.standard.set(run.flatMap { try? JSONEncoder().encode($0) }, forKey: Self.key)
    }
}
