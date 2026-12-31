import CoreEngine
import Foundation
import Observation
import Persistence

/// The walk-run (docs/specs/walk-run.md): the one under way, and saving, answering for
/// and removing finished ones. The finished ones themselves are in `TodayStore`'s
/// snapshot, with the rest of the log.
@Observable
final class RunStore {
    /// A run that has started and isn't saved yet. Everything it needs is in here, so a
    /// new plan or a closed app changes nothing about it.
    struct UnderWay: Codable, Equatable {
        let startedAt: Date
        let stage: RunStage
        let warmupSeconds: Int
        let cooldownSeconds: Int
        var clock: RunClock

        init(_ stage: RunStage, in plan: WalkRun, startingAt now: Date) {
            startedAt = now
            self.stage = stage
            warmupSeconds = plan.warmupSeconds
            cooldownSeconds = plan.cooldownSeconds
            clock = RunClock(startingAt: now.seconds)
        }

        var timeline: RunTimeline {
            RunTimeline(stage: stage, warmupSeconds: warmupSeconds, cooldownSeconds: cooldownSeconds)
        }
    }

    private(set) var underWay: UnderWay?
    /// The run just saved, while its question is on the screen.
    private(set) var justDone: Int64?
    /// The run's screen is up.
    var isOpen = false
    /// Alerts were refused, so nothing will sound.
    private(set) var isSilent = false
    /// Why the last save failed, in a sentence.
    private(set) var problem: String?
    private var isSaving = false
    private var isStarting = false

    private let database: AppDatabase?
    private let today: TodayStore

    private static let key = "runUnderWay"

    init(database: AppDatabase?, today: TodayStore) {
        self.database = database
        self.today = today
        underWay = UserDefaults.standard.data(forKey: Self.key)
            .flatMap { try? JSONDecoder().decode(UnderWay.self, from: $0) }
    }

    // MARK: Opening and closing

    func open() {
        isOpen = true
        Task { isSilent = await RunAlerts.areRefused() }
    }

    func close() {
        isOpen = false
        justDone = nil
    }

    /// The app is on the screen again. A run that ended meanwhile is saved, and one
    /// that hasn't comes back up. Returns whether there's something to show.
    @discardableResult
    func wake() async -> Bool {
        RunAlerts.clearDelivered()
        await settle()
        guard underWay != nil || justDone != nil else { return false }
        open()
        return true
    }

    // MARK: The run under way

    func start(_ stage: RunStage, in plan: WalkRun) async {
        guard underWay == nil, !isStarting else { return }
        isStarting = true
        defer { isStarting = false }
        // Asked before the clock starts, so the question doesn't eat into the warm-up.
        if await RestAlert.shouldAsk() { await RestAlert.requestPermission() }
        isSilent = await RunAlerts.areRefused()
        problem = nil
        keep(UnderWay(stage, in: plan, startingAt: .now))
        setAlerts()
    }

    func pause() {
        change { run, now in run.clock.pause(at: now, in: run.timeline) }
    }

    func resume() {
        change { run, now in run.clock.resume(at: now) }
    }

    /// Goes on to the next part. Skipping the last one ends the run.
    func skipPart() async {
        change { run, now in run.clock.skipPart(at: now, in: run.timeline) }
        if let run = underWay, run.clock.isOver(at: Date.now.seconds, in: run.timeline) { await end() }
    }

    /// Ends the run here, by hand.
    func end() async {
        RunAlerts.cancel()
        await save(endingAt: Date.now.seconds)
        // It didn't save, so it goes on, and so do its cues.
        if underWay != nil { setAlerts() }
    }

    /// Waits for the run to end, then saves it, whichever screen is up. Started again
    /// whenever the clock changes.
    func waitForEnd() async {
        guard let run = underWay, let end = run.clock.end(of: run.timeline) else { return }
        // A hair past it, so the end is behind when it's checked.
        guard (try? await Task.sleep(for: .seconds(max(0, end - Date.now.seconds) + 0.02))) != nil else { return }
        await settle()
    }

    /// Saves the run if its time is up, as finished when it ended, however long ago.
    func settle() async {
        guard let run = underWay, let end = run.clock.end(of: run.timeline), end <= Date.now.seconds else { return }
        await save(endingAt: end)
    }

    private func change(_ change: (inout UnderWay, Double) -> Void) {
        guard var run = underWay else { return }
        change(&run, Date.now.seconds)
        keep(run)
        setAlerts()
    }

    private func setAlerts() {
        guard let run = underWay else { return }
        RunAlerts.set(run.clock.changes(at: Date.now.seconds, in: run.timeline), rounds: run.stage.rounds)
    }

    private func save(endingAt moment: Double) async {
        guard let run = underWay, !isSaving else { return }
        isSaving = true
        defer { isSaving = false }
        let jogged = Int(run.clock.jogged(at: moment, in: run.timeline).reduce(0, +).rounded())
        guard jogged > 0 else {
            // Nothing was jogged, so there's nothing to keep.
            keep(nil)
            close()
            return
        }
        guard let database else { return }
        let finished = FinishedRun(
            logged: LoggedRun(
                day: Day.on(run.startedAt), stage: run.stage, joggedSeconds: min(jogged, run.stage.jogging)
            ),
            seconds: max(jogged, Int(run.clock.elapsed(at: moment, in: run.timeline).rounded())),
            startedAt: run.startedAt, finishedAt: Date(timeIntervalSinceReferenceDate: moment)
        )
        do {
            let id = try await database.saveRun(finished, at: .now)
            problem = nil
            await today.refresh()
            justDone = id
            keep(nil)
        } catch {
            problem = "The run didn't save: \(error.localizedDescription)"
        }
    }

    /// Holds on to the run under way, here and in the preferences.
    private func keep(_ run: UnderWay?) {
        underWay = run
        UserDefaults.standard.set(run.flatMap { try? JSONEncoder().encode($0) }, forKey: Self.key)
    }

    // MARK: Finished runs

    func setFeel(_ feel: RunFeel, of id: Int64) async {
        await save { try await $0.setFeel(feel, ofRun: id, at: .now) }
    }

    func remove(_ id: Int64) async {
        await save { try await $0.removeRun(id) }
    }

    private func save(_ change: (AppDatabase) async throws -> Void) async {
        guard let database else { return }
        do {
            try await change(database)
            problem = nil
            await today.refresh()
        } catch {
            problem = "That didn't save: \(error.localizedDescription)"
        }
    }
}

extension Date {
    /// The engine's kind of moment: seconds from one fixed point.
    var seconds: Double { timeIntervalSinceReferenceDate }
}
