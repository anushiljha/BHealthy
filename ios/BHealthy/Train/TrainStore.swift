import CoreEngine
import Foundation
import Observation
import Persistence

/// What the Train tab lists, and what can be done to a past session. The history
/// itself is Today's; this reads the sessions' names beside it and works the
/// exercise list out, off the main thread.
@Observable
final class TrainStore {
    /// Nil until the first read.
    private(set) var groups: [ExerciseGroup]?
    private(set) var sessions: TrainSnapshot?
    /// Why the last read or save failed, in a sentence.
    private(set) var problem: String?

    private let database: AppDatabase?
    private let today: TodayStore

    init(database: AppDatabase?, today: TodayStore) {
        self.database = database
        self.today = today
    }

    /// Reads both lists again, for `program` and the history Today has now.
    func refresh(program: Program) async {
        guard let database, let snapshot = today.snapshot else { return }
        do {
            let read = try await database.trainSnapshot()
            let groups = await Self.exerciseList(
                of: program, in: today.phase(in: program),
                steps: snapshot.weightSteps[today.gym(in: program).id] ?? [:],
                dropped: read.droppedExercises, history: snapshot.finished.map(\.logged)
            )
            guard !Task.isCancelled else { return }
            sessions = read
            self.groups = groups
            problem = nil
        } catch {
            problem = "Train couldn't read your sessions: \(error.localizedDescription)"
        }
    }

    @concurrent
    nonisolated private static func exerciseList(
        of program: Program, in phase: Phase, steps: [String: Double], dropped: [Exercise], history: [LoggedSession]
    ) async -> [ExerciseGroup] {
        RulesEngine(program: program).exerciseList(in: phase, steps: steps, dropped: dropped, history: history)
    }

    // MARK: A past session

    /// Opens a finished session with the plan and the history it was logged by.
    func open(_ id: Int64) async -> SessionStore? {
        guard let database else { return nil }
        do {
            let session = try await database.reopenSession(id)
            problem = nil
            return SessionStore(
                program: session.program, database: database, live: session.live, history: session.earlier,
                steps: session.weightSteps, loads: [:]
            )
        } catch {
            problem = "The session didn't open: \(error.localizedDescription)"
            return nil
        }
    }

    /// Moves a session to Recently deleted. Returns whether it went.
    func delete(_ id: Int64) async -> Bool {
        await change { try await $0.deleteSession(id, at: .now) }
    }

    /// Puts a session back from Recently deleted.
    func putBack(_ id: Int64) async {
        _ = await change { try await $0.putBackSession(id) }
    }

    /// Every number on every tab comes from the history, so Today reads it again.
    private func change(_ change: (AppDatabase) async throws -> Void) async -> Bool {
        guard let database else { return false }
        do {
            try await change(database)
            problem = nil
            await today.refresh()
            return true
        } catch {
            problem = "That didn't save: \(error.localizedDescription)"
            return false
        }
    }
}
