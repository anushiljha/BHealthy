import CoreEngine
import DesignSystem
import DesignTokens
import Observation
import Persistence

/// Where you are in the live session: the whole workout, the warm-up or a lift.
/// It lasts as long as the screen does. After a relaunch the logged sets say
/// where you were, and the warm-up starts over.
@Observable
final class SessionFlow: Identifiable {
    enum Screen {
        case list, warmup, lift
    }

    /// The workout picked by hand, if it was, to lay it out again before it starts.
    var picked: PickedWorkout?
    private(set) var store: SessionStore
    private(set) var screen: Screen
    private(set) var run: WarmupRun
    /// The lift whose new plant is growing while the cat cheers, by its number.
    /// The card has already moved on; the scene follows when this ends.
    private(set) var cheeredLift: Int?
    /// The lift you asked to start with, by its block and slot.
    private var asked: (block: Int, slot: Int)?
    /// True while a tap that starts the session is still saving.
    private var isStarting = false
    /// Where a set was opened to change it, to go back there.
    private var changedFrom = Screen.lift

    init(store: SessionStore, picked: PickedWorkout? = nil) {
        self.store = store
        self.picked = picked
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
        store.goBack()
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

    /// Goes straight to a lift in the scene's sky.
    func hop(to slot: SessionSlot) async {
        cheeredLift = nil
        await openLift(at: slot.position)
    }

    /// Leaves the list for the lift you're at, after a tap on the Lock Screen.
    func showNextSet() async {
        guard screen == .list, let here = store.here else { return }
        await openLift(at: here.position)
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
        // The lift on the card says where you are from here on.
        asked = nil
        if store.openSlot?.number != slot.number || store.mode != .logging { store.open(slot) }
        screen = .lift
    }

    // MARK: The lift

    /// The lifts the scene shows. While a new plant grows its lift stays in the
    /// middle, with the one the card has moved on to beside it.
    var sceneLifts: [(place: LiftStage.Place, slot: SessionSlot)] {
        let cheered = cheeredLift.flatMap { number in store.slots.first { $0.number == number } }
        guard let middle = cheered ?? store.openSlot else { return [] }
        var lifts: [(place: LiftStage.Place, slot: SessionSlot)] = [(.middle, middle)]
        guard store.mode == .logging, store.typing == nil else { return lifts }
        let open = store.openSlot.flatMap { $0.number == middle.number ? nil : $0 }
        let next = (open ?? store.upNext).flatMap { $0.number == middle.number ? nil : $0 }
        let waiting = store.waiting(besides: [middle.number, next?.number ?? middle.number])
        if let next { lifts.append((.next, next)) }
        if let waiting { lifts.append((.waiting, waiting)) }
        return lifts
    }

    /// Logs the open set. The next one's card opens at once, so nothing you tap
    /// meanwhile is lost, while the plant grows and the cat cheers. Log itself
    /// waits for that, so tapping it twice can't log a set of the next lift.
    func log() async {
        guard cheeredLift == nil, let lift = store.openSlot?.number else { return }
        cheeredLift = lift
        guard await store.logOpenSet() else {
            cheeredLift = nil
            return
        }
        try? await Task.sleep(for: .seconds(Motion.growDuration))
        guard cheeredLift == lift else { return }
        cheeredLift = nil
        if screen == .lift { listWhenOver() }
    }

    /// Logs the set the Lock Screen's button names. The screen goes on from it as it
    /// does from the card's own button, but with nobody there to see the cat cheer.
    func log(_ set: SetToLog) async {
        cheeredLift = nil
        await store.log(set)
        switch screen {
        case .list: break
        case .warmup: await leaveWarmupWhenOver()
        case .lift: listWhenOver()
        }
    }

    func skipSet() async {
        guard cheeredLift == nil else { return }
        await store.skipOpenSet()
        listWhenOver()
    }

    /// Passes over what's left of the lift on the card.
    func skipLift() async {
        cheeredLift = nil
        await store.skipOpenLift()
        keepWarmupOver()
        listWhenOver()
    }

    /// Leaves the lift on the card for the end.
    func putOffLift() async {
        cheeredLift = nil
        await store.putOffOpenLift()
        keepWarmupOver()
    }

    /// Does another lift in this one's place. The lighter sets are a lift's own, so on
    /// the list they start again for the one the warm-up now leads to.
    func swap(_ slot: SessionSlot, for choice: SwapChoice, keeping: Bool) async {
        let isLead = lead?.number == slot.number
        guard await store.swap(slot, for: choice, keeping: keeping) else { return }
        if screen == .lift {
            keepWarmupOver()
        } else if isLead {
            run.restartLighterSets()
        }
    }

    /// Once you're on a lift's card the warm-up is behind you, even if the lift that
    /// takes its place has more lighter sets.
    private func keepWarmupOver() {
        if warmupStep != nil { run.skipRest() }
    }

    /// With nothing left to do, the list has the button that finishes.
    private func listWhenOver() {
        if store.mode == .logging, store.here == nil { screen = .list }
    }

    // MARK: Changing a set

    func change(_ position: SetPosition) {
        beginChange()
        store.change(position)
    }

    /// Opens a skipped set, the `number`th on its lift's island, to log it after all.
    func takeBack(_ number: Int, of slot: SessionSlot) {
        beginChange()
        store.takeBack(number, of: slot)
    }

    private func beginChange() {
        cheeredLift = nil
        if store.mode == .logging { changedFrom = screen }
        screen = .lift
    }

    func saveChange() async {
        if await store.saveChange() { endChange() }
    }

    func removeSet() async {
        if await store.removeOpenSet() { endChange() }
    }

    /// Back to where you were, with nothing changed since the last save.
    func endChange() {
        let isSomethingLeft = store.goBack()
        screen = changedFrom == .list || !isSomethingLeft ? .list : .lift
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
