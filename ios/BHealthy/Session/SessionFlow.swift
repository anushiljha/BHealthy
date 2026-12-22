import CoreEngine
import DesignSystem
import Observation
import Persistence

/// Where you are in the live session: the whole workout, the warm-up or a lift.
/// It lasts as long as the screen does. After a relaunch the logged sets say
/// where you were, and the warm-up starts over.
@Observable
final class SessionFlow {
    enum Screen {
        case list, warmup, lift
    }

    private(set) var store: SessionStore
    private(set) var screen: Screen
    private(set) var run: WarmupRun
    /// The lift you asked to start with, by its block and slot.
    private var asked: (block: Int, slot: Int)?
    /// True while a tap that starts the session is still saving.
    private var isStarting = false

    init(store: SessionStore) {
        self.store = store
        run = WarmupRun(moves: store.warmup?.items.count ?? 0)
        screen = store.live.loggedSetCount > 0 && store.here != nil ? .lift : .list
    }

    /// Takes the session laid out again, for another gym or a new plan. Once it's
    /// started, it stays as it is.
    func replace(with store: SessionStore) {
        guard !self.store.isStarted else { return }
        self.store = store
        run = WarmupRun(moves: store.warmup?.items.count ?? 0)
        asked = nil
    }

    // MARK: Reading it

    /// The lift the warm-up leads to, or nil once nothing is left.
    var lead: SessionSlot? {
        if let asked, let slot = slot(at: asked), !slot.live.lift.isFinished { return slot }
        return store.here
    }

    var lighterSets: [RampSet] {
        lead.map { store.lighterSets(for: $0) } ?? []
    }

    /// What the warm-up asks for now. Nil once it's over, which logging a set
    /// also makes it.
    var warmupStep: WarmupRun.Step? {
        guard store.live.loggedSetCount == 0 else { return nil }
        return run.step(lighterSets: lighterSets.count)
    }

    private func slot(at place: (block: Int, slot: Int)) -> SessionSlot? {
        store.slots.first { $0.position == place }
    }

    // MARK: Moving around

    func showList() {
        store.commitTyping()
        screen = .list
    }

    /// The list's main button: the warm-up until it's over, then the lift you're at.
    func carryOn() async {
        guard let lead else { return }
        await go(to: lead)
    }

    /// Goes to a lift, by way of the warm-up while that isn't over. The lighter
    /// sets are the lift's own, so another lift starts them again.
    func go(to slot: SessionSlot) async {
        let place = slot.position
        let isSame = lead.map { $0.position == place } ?? false
        guard await start() else { return }
        if !isSame { run.restartLighterSets() }
        asked = place
        if warmupStep == nil {
            await openLift(at: place)
        } else {
            screen = .warmup
        }
    }

    func openWarmup() async {
        guard warmupStep != nil, await start() else { return }
        screen = .warmup
    }

    /// Opens a logged set to change it.
    func change(_ position: SetPosition) {
        store.open(position)
        screen = .lift
    }

    private func start() async -> Bool {
        guard !isStarting else { return false }
        isStarting = true
        defer { isStarting = false }
        return await store.begin()
    }

    private func openLift(at place: (block: Int, slot: Int)) async {
        guard let slot = slot(at: place) else { return }
        await store.stopWaiting(slot)
        store.open(store.nextSet(of: slot))
        screen = .lift
    }

    // MARK: The warm-up

    /// Goes on from the move or lighter set on the card, done or passed over.
    func pass(done: Bool) async {
        guard warmupStep != nil else { return }
        run.pass(done: done)
        await leaveWarmupWhenOver()
    }

    /// Passes over what's left of the warm-up, the lighter sets included.
    func skipWarmup() async {
        run.skipRest()
        await leaveWarmupWhenOver()
    }

    private func leaveWarmupWhenOver() async {
        guard warmupStep == nil else { return }
        if let lead {
            await openLift(at: lead.position)
        } else {
            screen = .list
        }
    }

    // MARK: Ending

    /// Saves the workout, or drops it when nothing was logged.
    func finish() async {
        guard store.live.loggedSetCount > 0 else {
            await store.leave()
            return
        }
        await store.finish()
        if store.isClosed { Haptics.play(.workoutSaved) }
    }
}
