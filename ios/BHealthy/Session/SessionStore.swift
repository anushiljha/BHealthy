import CoreEngine
import DesignSystem
import Foundation
import Observation
import Persistence

/// One slot of the session as the screen needs it: the stored slot with its
/// sets, the plan's exercise and slot, and the engine's suggestion.
struct SessionSlot {
    let live: LiveSlot
    let exercise: Exercise
    /// The plan's slot, with the lift the plan names and its swaps, whichever of
    /// them is done here.
    let planned: Slot?
    /// Its place among the workout's lifts, from 0.
    let number: Int
    let suggestion: Suggestion

    var position: (block: Int, slot: Int) { (live.block, live.slot) }

    /// "A1": the block's letter and the slot's place in it.
    var tag: String {
        "\(Workout.blockLetter(live.block))\(live.slot + 1)"
    }

    /// The plan's cue, unless another lift is swapped in: it's advice for its own.
    var cue: String? {
        planned?.exercise == exercise.id ? planned?.cue : nil
    }

    /// The number its next set goes by. A skipped set keeps its own, so after one
    /// logged and one skipped this is 3.
    var nextNumber: Int { min(live.lift.nextSet.set, live.plannedSets.high) }

    /// Where the lift stands, for the list and the dots. The one you're at isn't
    /// waiting any more.
    func state(isHere: Bool) -> SessionLift.State {
        isHere && live.lift.state == .putOff ? .toDo : live.lift.state
    }
}

/// A lift that can take another's place, as the swap sheet shows it.
struct SwapChoice: Identifiable {
    let exercise: Exercise
    let loadedWith: Exercise.LoadedWith?
    /// What you did last time you did it.
    let lastTime: LoggedExercise?
    /// The lift the plan names, offered to swap back to.
    let isPlansOwn: Bool

    var id: String { exercise.id }
}

/// The live session: what's logged, the set that's open and the rest running.
/// Every set is saved the moment it's logged; the store keeps the latest copy
/// the database hands back. Until you start, the session is only here.
@Observable
final class SessionStore: Identifiable {
    /// What the card is for.
    enum Mode: Equatable {
        /// The lift's next set.
        case logging
        /// A logged set, to change it.
        case changing
        /// A skipped set, to log it after all. The number is its place on the island.
        case takingBack(Int)
    }

    /// The two numbers on the card.
    enum Field: Hashable {
        case weight, count
    }

    /// The open set's numbers before they're saved.
    struct Draft: Equatable {
        var weight = 0.0
        var count = 0
        var drops: [Drop] = []
        /// Asked for once a set is logged, so only a set being changed has them.
        var rir: Int?
        var note = ""
    }

    struct Rest: Equatable {
        let id = UUID()
        /// When the set it follows was logged. The whole rest is worked out from it.
        let started: Date
        let clock: RestClock
        /// The set it follows, and the one it leads to, if any is left.
        let after: SetPosition
        var next: SetPosition?
        /// Kept here, so what changes with it needn't watch the clock.
        private(set) var phase = RestClock.Phase.resting

        var goDate: Date {
            started.addingTimeInterval(Double(clock.window.high))
        }

        /// Seconds since it started, to the hundredth, so a tick on the second never
        /// lands a hair before it.
        func elapsed(at date: Date) -> Double {
            max(0, (date.timeIntervalSince(started) * 100).rounded() / 100)
        }

        /// Brings the phase up to now.
        mutating func update() {
            phase = clock.phase(after: elapsed(at: .now))
        }
    }

    /// Stays the same as the session is saved, so the screen showing it does too.
    let id = UUID()

    let program: Program
    let engine: RulesEngine
    let workout: Workout?
    let week: PlanWeek
    private(set) var live: LiveSession
    /// What starting saves, with the skips made on the list. Nil once it's saved.
    private var unsaved: SessionStart?
    private(set) var slots: [SessionSlot] = []
    /// Your weight steps at this session's gym, where they aren't the plan's.
    private(set) var steps: [String: Double]
    /// Plates or a pin, where you picked one at this session's gym.
    private var loads: [String: Exercise.LoadedWith]

    /// The set on the card.
    private(set) var selected: SetPosition
    private(set) var mode = Mode.logging
    private(set) var draft = Draft()
    /// The drop whose numbers the card shows, or nil for the set's own.
    private(set) var openDrop: Int?
    /// Whether a bodyweight lift shows a weight to add.
    private(set) var addsWeight = false
    /// Changes whenever the card opens on something else, so its controls start
    /// afresh there.
    private(set) var opening = 0
    /// The number being typed on the pad, if any.
    private(set) var typing: Field?
    private(set) var entry: NumberEntry?
    /// The numbers the open set started from.
    private var opened = Draft()
    /// The set that was open before one was changed, to go back to.
    private var paused: (lift: Int, draft: Draft, opened: Draft, addsWeight: Bool)?
    private(set) var rest: Rest?
    /// Set when Finish saved the session or Back left it, so the screen closes.
    private(set) var isClosed = false
    /// Left with a set logged, to carry on with later.
    private(set) var isLeftOpen = false
    private(set) var problem: String?

    private let database: AppDatabase
    private let history: [LoggedSession]
    private var restTimer: Task<Void, Never>?

    /// Reads the open session and what it needs: nil when none is open.
    static func load(database: AppDatabase, program: Program) async throws -> SessionStore? {
        guard let live = try await database.liveSession() else { return nil }
        let now = try await database.todaySnapshot()
        return SessionStore(
            program: program, database: database, live: live,
            history: now.finished.map(\.logged).filter { $0.day <= live.day },
            steps: now.weightSteps[live.gym] ?? [:], loads: now.machineLoads[live.gym] ?? [:]
        )
    }

    /// A session to look over and change before `begin()` saves it.
    convenience init(
        starting start: SessionStart, program: Program, database: AppDatabase,
        history: [LoggedSession], steps: [String: Double], loads: [String: Exercise.LoadedWith]
    ) {
        self.init(
            program: program, database: database, live: LiveSession(before: start), history: history,
            steps: steps, loads: loads
        )
        unsaved = start
    }

    /// `program` is the plan as it's written, without your kept swaps: the session's
    /// slots already say which lift is done, and the plan's own is there to go back to.
    init(
        program: Program, database: AppDatabase, live: LiveSession, history: [LoggedSession],
        steps: [String: Double], loads: [String: Exercise.LoadedWith]
    ) {
        self.program = program
        self.engine = RulesEngine(program: program)
        self.database = database
        self.live = live
        self.history = history
        self.workout = program.workout(live.workout)
        let counted = history.filter(\.counts)
        let type = program.weekType(live.weekType) ?? program.weekType(program.weeks.defaultType) ?? program.weeks.types[0]
        self.week = PlanWeek(
            number: RulesEngine(program: program).weekNumber(on: live.day, history: counted),
            type: type,
            isPicked: live.pickedWeek
        )
        self.steps = steps
        self.loads = loads
        self.selected = SetPosition(block: 0, slot: 0, set: 1)

        rebuildSlots()
        guard !isPast else { return }
        openNext(after: lastLogged)
        if let lastLogged { startRest(after: lastLogged) }
    }

    // MARK: Reading the session

    /// Whether it's a finished session, opened again from the Train tab. Nothing
    /// comes next in one: its sets are only there to look over and fix.
    var isPast: Bool { live.finishedAt != nil }

    /// Whether it was done on an earlier day and is being typed in: there's nothing to
    /// warm up for, and no rest to wait out.
    var isAddedLater: Bool { live.isAddedLater }

    /// The workout's blocks, each with its lifts.
    var blocks: [[SessionSlot]] {
        Dictionary(grouping: slots, by: \.live.block).sorted { $0.key < $1.key }.map(\.value)
    }

    func slot(_ position: SetPosition) -> SessionSlot? {
        slots.first { $0.live.block == position.block && $0.live.slot == position.slot }
    }

    func loggedSet(_ position: SetPosition) -> LiveSet? {
        guard let slot = slot(position), position.set <= slot.live.sets.count else { return nil }
        return slot.live.sets[position.set - 1]
    }

    func isLogged(_ position: SetPosition) -> Bool {
        loggedSet(position) != nil
    }

    /// The set the engine says to do after `position`, or first when it's nil.
    func next(after position: SetPosition?) -> SetPosition? {
        RulesEngine.nextSet(in: live.slots.map(\.lift), after: position)
            .flatMap { slot($0) }
            .map { nextSet(of: $0) }
    }

    /// Where a slot's next set goes. Logged sets have no gaps, so this comes
    /// straight after them.
    func nextSet(of slot: SessionSlot) -> SetPosition {
        SetPosition(block: slot.live.block, slot: slot.live.slot, set: slot.live.sets.count + 1)
    }

    var lastLogged: SetPosition? { live.lastLogged }

    /// The lift you're at: the one whose next set is open, else the one that comes
    /// next. Nil once nothing is left.
    var here: SessionSlot? {
        guard !isPast else { return nil }
        if let open = slot(selected), !isLogged(selected), !open.live.lift.isFinished, !open.live.isPutOff {
            return open
        }
        return next(after: lastLogged).flatMap { slot($0) }
    }

    /// Last time's set with this number, shown as the ghost numbers.
    func lastTime(_ position: SetPosition) -> LoggedSet? {
        guard let sets = slot(position)?.suggestion.lastTime?.sets, position.set <= sets.count else { return nil }
        return sets[position.set - 1]
    }

    /// How the set at `position` went, against last time's same set.
    func result(of set: LiveSet, at position: SetPosition) -> SetResult? {
        guard let slot = slot(position) else { return nil }
        return RulesEngine.result(
            weight: set.weight, count: set.count, target: slot.live.target, load: slot.exercise.load,
            lastTime: lastTime(position)
        )
    }

    /// The lift on the card.
    var openSlot: SessionSlot? { slot(selected) }

    /// The number the open set goes by.
    var openNumber: Int {
        guard let slot = openSlot else { return selected.set }
        return switch mode {
        case .logging: slot.nextNumber
        case .changing: selected.set
        case .takingBack(let number): number
        }
    }

    /// The set to log next and its numbers, for the Lock Screen: the open card's as you
    /// left them, even under a set being changed, else what its card would open with.
    /// Nil once nothing is left.
    var toLog: (slot: SessionSlot, draft: Draft)? {
        if mode != .logging, let paused, let slot = slots.first(where: { $0.number == paused.lift }),
           !slot.live.lift.isFinished {
            return (slot, paused.draft == paused.opened ? start(of: slot) : paused.draft)
        }
        guard let slot = here else { return nil }
        return (slot, mode == .logging && slot.number == openSlot?.number ? draft : start(of: slot))
    }

    /// The lift that comes once the open set is logged, when it's another one.
    var upNext: SessionSlot? {
        guard mode == .logging, let open = openSlot, !open.live.lift.isFinished,
              let next = RulesEngine.setAfter(open.live.lift, in: live.slots.map(\.lift)).flatMap({ slot($0) }),
              next.number != open.number
        else { return nil }
        return next
    }

    /// One lift left half done, or else put off, besides the ones already shown.
    func waiting(besides shown: [Int]) -> SessionSlot? {
        let others = slots.filter { !$0.live.lift.isFinished && !shown.contains($0.number) }
        let isHalfDone = { (slot: SessionSlot) in slot.live.sets.count + slot.live.skippedSets > 0 }
        return others.first(where: isHalfDone) ?? others.first { $0.live.isPutOff }
    }

    // MARK: The warm-up

    var warmup: Warmup? {
        isAddedLater ? nil : workout?.warmup.flatMap { program.warmup($0) }
    }

    /// The lighter sets that end the warm-up when you start with `slot`.
    func lighterSets(for slot: SessionSlot) -> [RampSet] {
        guard let workout, !isAddedLater else { return [] }
        return engine.rampUp(
            for: slot.exercise, in: workout, startingWeight: slot.suggestion.weight, step: step(for: slot)
        )
    }

    // MARK: Starting, and the whole-workout list

    var isStarted: Bool { unsaved == nil }

    /// Saves the session as it stands on the list. Returns whether it's saved.
    func begin() async -> Bool {
        guard var start = unsaved else { return true }
        start.startedAt = .now
        do {
            live = try await database.startSession(start)
            unsaved = nil
            rebuildSlots()
            problem = nil
            return true
        } catch {
            problem = "The session didn't start: \(error.localizedDescription)"
            return false
        }
    }

    /// Passes over every set of a lift that's left.
    func skip(_ slot: SessionSlot) async {
        await setSkips(slot.live.plannedSets.high - slot.live.sets.count, in: slot)
    }

    func putBack(_ slot: SessionSlot) async {
        await setSkips(0, in: slot)
    }

    private func setSkips(_ count: Int, in slot: SessionSlot) async {
        guard !changeUnsaved(slot, { $0.skippedSets = count }) else { return }
        await write { try await $0.skipSets(count, inSlot: slot.live.id) }
    }

    /// Changes a lift of a session that isn't saved yet. Returns false once it is,
    /// when the change belongs in the database.
    private func changeUnsaved(_ slot: SessionSlot, _ change: (inout PlannedSlot) -> Void) -> Bool {
        guard var start = unsaved else { return false }
        if let index = start.slots.firstIndex(where: { $0.block == slot.live.block && $0.slot == slot.live.slot }) {
            change(&start.slots[index])
            unsaved = start
            live = LiveSession(before: start)
            rebuildSlots()
        }
        return true
    }

    /// Ends a lift's wait, since you went to it yourself.
    func stopWaiting(_ slot: SessionSlot) async {
        guard slot.live.isPutOff else { return }
        await write { try await $0.setPutOff(false, inSlot: slot.live.id) }
    }

    /// Passes over the open set and goes on to the next one. A rest already running
    /// carries on.
    func skipOpenSet() async {
        dropTyping()
        guard mode == .logging, let slot = openSlot, !slot.live.lift.isFinished else { return }
        let position = selected
        let skips = slot.live.skippedSets + 1
        await setSkips(skips, in: slot)
        guard self.slot(position)?.live.skippedSets == skips else { return }
        openNext(after: position)
    }

    /// Passes over what's left of the lift on the card and goes on to the next one.
    func skipOpenLift() async {
        dropTyping()
        guard mode == .logging, let slot = openSlot, !slot.live.lift.isFinished else { return }
        let position = selected
        await skip(slot)
        guard self.slot(position)?.live.lift.isFinished == true else { return }
        openNext(after: position)
    }

    // MARK: Doing a lift later, or another one

    /// Whether the lift on the card can wait: another one has to be left.
    var canPutOff: Bool {
        guard mode == .logging, let open = openSlot, !open.live.lift.isFinished else { return false }
        return slots.contains { $0.number != open.number && !$0.live.lift.isFinished }
    }

    /// Puts the lift on the card off until the others are over, and goes on to the
    /// next one.
    func putOffOpenLift() async {
        dropTyping()
        guard canPutOff, let slot = openSlot else { return }
        let position = selected
        var waits: [Int64: Bool] = [:]
        for (old, new) in zip(live.slots, RulesEngine.puttingOff(slot.live.lift, in: live.slots.map(\.lift)))
        where old.isPutOff != new.isPutOff {
            waits[old.id] = new.isPutOff
        }
        if !waits.isEmpty {
            await write { try await $0.setPutOff(waits) }
            guard problem == nil else { return }
        }
        openNext(after: position)
    }

    /// Whether another lift can take this one's place: not once it has a logged set,
    /// so no set ends up under the wrong one.
    func canSwap(_ slot: SessionSlot) -> Bool {
        guard slot.live.sets.isEmpty, !slot.live.lift.isFinished, let planned = slot.planned else { return false }
        return !planned.choices(besides: slot.exercise.id).isEmpty
    }

    /// The lifts that can take this one's place, as the swap sheet lists them.
    func swaps(for slot: SessionSlot) -> [SwapChoice] {
        guard canSwap(slot), let planned = slot.planned else { return [] }
        return planned.choices(besides: slot.exercise.id).compactMap { id in
            guard let exercise = program.exercise(id) else { return nil }
            let loadedWith = exercise.loadedWith(picked: loads[id])
            return SwapChoice(
                exercise: exercise, loadedWith: loadedWith,
                lastTime: suggestion(for: exercise, target: slot.live.target, loadedWith: loadedWith).lastTime,
                isPlansOwn: id == planned.exercise
            )
        }
    }

    /// Puts another lift in this one's place, at its sets and target: for today, or
    /// from now on in this workout at this gym. Returns whether it's in.
    func swap(_ slot: SessionSlot, for choice: SwapChoice, keeping: Bool) async -> Bool {
        guard canSwap(slot), let planned = slot.planned else { return false }
        let kept = keeping
            ? KeptSwap(workout: live.workout, gym: live.gym, exercise: planned.exercise, swap: choice.exercise.id)
            : nil
        if isStarted {
            await write {
                try await $0.swapExercise(
                    inSlot: slot.live.id, for: choice.exercise.id, loadedWith: choice.loadedWith, keeping: kept
                )
            }
            guard problem == nil else { return false }
        } else {
            // A kept swap stays even if the session never starts.
            if let kept {
                do {
                    try await database.keepSwap(kept)
                } catch {
                    problem = "The swap didn't save: \(error.localizedDescription)"
                    return false
                }
            }
            _ = changeUnsaved(slot) {
                $0.exercise = choice.exercise.id
                $0.loadedWith = choice.loadedWith
            }
            problem = nil
        }
        // The card opens again, at the other lift's own weight.
        if mode == .logging, let open = openSlot, open.number == slot.number { self.open(open) }
        return true
    }

    // MARK: Opening a set

    /// Opens a lift at its next set, at the engine's weight and last time's count.
    func open(_ slot: SessionSlot) {
        show(nextSet(of: slot), mode: .logging, draft: start(of: slot), addsWeight: false)
    }

    /// Opens the set that comes after `position`. With none left, the card stays as
    /// it is.
    private func openNext(after position: SetPosition?) {
        if let next = next(after: position).flatMap({ slot($0) }) { open(next) }
    }

    /// Opens a logged set to change it.
    func change(_ position: SetPosition) {
        guard let set = loggedSet(position) else { return }
        pause()
        show(
            position, mode: .changing,
            draft: Draft(
                weight: set.weight, count: set.count, drops: set.drops, rir: set.rir, note: set.note ?? ""
            ),
            addsWeight: false
        )
    }

    /// Opens a skipped set, the `number`th on its lift's island, to log it after all.
    func takeBack(_ number: Int, of slot: SessionSlot) {
        guard slot.live.skippedSets > 0 else { return }
        pause()
        show(nextSet(of: slot), mode: .takingBack(number), draft: start(of: slot), addsWeight: false)
    }

    /// Goes back from changing a set to the one that was open, or to the next one to
    /// do. Numbers you had already changed there stay; untouched ones start afresh,
    /// so they follow a weight you just corrected. Returns whether there is one.
    @discardableResult
    func goBack() -> Bool {
        guard mode != .logging else { return true }
        let paused = self.paused
        self.paused = nil
        guard !isPast else {
            mode = .logging
            return false
        }
        if let paused, let slot = slots.first(where: { $0.number == paused.lift }), !slot.live.lift.isFinished {
            if paused.draft == paused.opened {
                open(slot)
            } else {
                show(nextSet(of: slot), mode: .logging, draft: paused.draft, addsWeight: paused.addsWeight)
                opened = paused.opened
            }
            return true
        }
        guard let next = next(after: lastLogged).flatMap({ slot($0) }) else {
            mode = .logging
            return false
        }
        open(next)
        return true
    }

    private func pause() {
        dropTyping()
        guard mode == .logging, let open = openSlot else { return }
        paused = (open.number, draft, opened, addsWeight)
    }

    private func start(of slot: SessionSlot) -> Draft {
        let start = RulesEngine.start(
            setNumber: slot.live.sets.count + 1, suggestion: slot.suggestion, earlier: slot.live.loggedSets,
            target: slot.live.target
        )
        return Draft(weight: start.weight, count: start.count)
    }

    private func show(_ position: SetPosition, mode: Mode, draft: Draft, addsWeight: Bool) {
        typing = nil
        entry = nil
        openDrop = nil
        selected = position
        self.mode = mode
        self.draft = draft
        opened = draft
        self.addsWeight = addsWeight
        opening += 1
    }

    // MARK: The numbers on the card

    /// The most a weight can be, typed or on the wheel.
    static let maxWeight = 1000.0

    /// The open set's weight, or its open drop's.
    var weight: Double {
        get { openDrop.map { draft.drops[$0].weight } ?? draft.weight }
        set {
            if let openDrop {
                draft.drops[openDrop].weight = newValue
            } else {
                draft.weight = newValue
            }
        }
    }

    /// The open set's reps, or whatever its target counts, or its open drop's.
    var count: Int {
        get { openDrop.map { draft.drops[$0].count } ?? draft.count }
        set {
            if let openDrop {
                draft.drops[openDrop].count = newValue
            } else {
                draft.count = newValue
            }
        }
    }

    /// Whether the card shows a weight: always, but for a bodyweight lift with
    /// nothing added.
    var showsWeight: Bool {
        guard let slot = openSlot else { return false }
        return slot.exercise.load != .bodyweight || addsWeight || draft.weight > 0 || opened.weight > 0
    }

    /// Brings up a weight to add to a bodyweight lift, one step to start with.
    func addWeight() {
        guard let slot = openSlot, !showsWeight else { return }
        addsWeight = true
        draft.weight = step(for: slot)
        opening += 1
    }

    /// Opens the pad on a number. Tapping the other one while typing takes the
    /// first and moves on.
    func startTyping(_ field: Field) {
        guard let slot = openSlot, typing != field else { return }
        commitTyping()
        entry = field == .weight ? NumberEntry(weight: weight) : NumberEntry(count: count, kind: slot.live.target.kind)
        typing = field
    }

    func press(_ key: NumberEntry.Key) {
        entry?.press(key)
    }

    /// Takes the typed number. With nothing typed the old one stays.
    func commitTyping() {
        guard let typing, let entry else { return }
        dropTyping()
        guard let value = entry.value else { return }
        switch typing {
        case .weight: weight = min(value, Self.maxWeight)
        case .count: count = Int(value)
        }
        opening += 1
    }

    private func dropTyping() {
        typing = nil
        entry = nil
    }

    func step(for slot: SessionSlot) -> Double {
        steps[slot.exercise.id] ?? slot.exercise.defaultStep
    }

    // MARK: Logging and changing a set

    /// Saves the open set, starts its rest and opens the next one. Returns whether
    /// it was logged.
    func logOpenSet() async -> Bool {
        commitTyping()
        guard mode == .logging, let slot = openSlot, !slot.live.lift.isFinished else { return false }
        let position = selected
        let draft = self.draft
        await write {
            try await $0.logSet(
                inSlot: slot.live.id, weight: draft.weight, count: draft.count, drops: draft.drops, at: .now
            )
        }
        guard isLogged(position) else { return false }
        Haptics.play(isRoundDone(position) ? .supersetDone : .setLogged)
        startRest(after: position)
        openNext(after: position)
        return true
    }

    /// Logs the set the Lock Screen's button names, at the numbers it shows. A set
    /// that's already logged stays as it is.
    func log(_ set: SetToLog) async {
        guard let slot = slots.first(where: { $0.live.id == set.lift }), !slot.live.lift.isFinished,
              nextSet(of: slot).set == set.number
        else { return }
        let position = nextSet(of: slot)
        await write {
            try await $0.logSet(
                inSlot: set.lift, asNumber: set.number, weight: set.weight, count: set.count,
                drops: set.drops.map { Drop(weight: $0.weight, count: $0.count) }, at: .now
            )
        }
        guard isLogged(position) else { return }
        startRest(after: position)
        if mode == .logging {
            openNext(after: position)
        } else {
            // The card is on a set being changed, and goes on to the next one from there.
            paused = nil
        }
    }

    /// Saves the numbers of the set being changed, or logs the skipped one. Returns
    /// whether they were saved.
    func saveChange() async -> Bool {
        commitTyping()
        guard let slot = openSlot else { return false }
        let draft = self.draft
        switch mode {
        case .logging:
            return false
        case .changing:
            guard let set = loggedSet(selected) else { return false }
            await write { database in
                var saved = try await database.updateSet(
                    set.id, weight: draft.weight, count: draft.count, drops: draft.drops
                )
                if draft.rir != set.rir { saved = try await database.setRIR(draft.rir, forSet: set.id) }
                if draft.note != set.note ?? "" { saved = try await database.setNote(draft.note, forSet: set.id) }
                return saved
            }
        case .takingBack:
            await write {
                try await $0.logSet(
                    inSlot: slot.live.id, weight: draft.weight, count: draft.count, drops: draft.drops,
                    replacingSkipped: true, at: live.finishedAt ?? .now
                )
            }
            if problem == nil { Haptics.play(.setLogged) }
        }
        return problem == nil
    }

    /// A finished session keeps its only set: without it, it's the session that goes.
    var canRemoveSet: Bool { !isPast || live.loggedSetCount > 1 }

    /// Removes the set being changed, logged by mistake. Returns whether it's gone.
    func removeOpenSet() async -> Bool {
        guard mode == .changing, canRemoveSet, let set = loggedSet(selected) else { return false }
        let wasLast = lastLogged == selected
        await write { try await $0.removeSet(set.id) }
        guard problem == nil else { return false }
        // A rest may be running in another session, so a past one leaves it be.
        if wasLast, !isPast { endRest() }
        return true
    }

    /// Whether logging `position` finished a round of a superset.
    private func isRoundDone(_ position: SetPosition) -> Bool {
        let lifts = slots.filter { $0.live.block == position.block }.map(\.live.lift)
        guard lifts.count > 1, let logged = lifts.first(where: { $0.slot == position.slot }) else { return false }
        return lifts.allSatisfy { $0.isFinished || $0.logged + $0.skipped >= logged.logged + logged.skipped }
    }

    /// Saves the reps left in the tank of a logged set, or clears them.
    func setRIR(_ rir: Int?, at position: SetPosition) async {
        guard let set = loggedSet(position) else { return }
        await write { try await $0.setRIR(rir, forSet: set.id) }
    }

    /// The reps left and the note of the set being changed, saved with it.
    var rir: Int? {
        get { draft.rir }
        set { draft.rir = newValue }
    }

    var note: String {
        get { draft.note }
        set { draft.note = newValue }
    }

    // MARK: The lift's menu, and drops

    static let stepChoices = [5.0, 2.5, 1.0, 0.5]

    /// Sets the weight step, kept for this exercise at this gym.
    func setStep(_ step: Double) async {
        guard let slot = openSlot else { return }
        steps[slot.exercise.id] = step
        opening += 1
        do {
            try await database.setWeightStep(
                step, planStep: slot.exercise.defaultStep, exercise: slot.exercise.id, gym: live.gym
            )
            problem = nil
        } catch {
            problem = "The weight step didn't save: \(error.localizedDescription)"
        }
    }

    /// Switches the open lift between plates and a pin, kept for it at this gym.
    /// Its suggestion follows, since the two never compare, unless you've already
    /// set a weight.
    func switchLoad(_ load: Exercise.LoadedWith) async {
        guard let slot = openSlot, slot.exercise.load == .total, slot.live.loadedWith != load else { return }
        await write { try await $0.switchLoad(load, planLoad: slot.exercise.defaultLoadedWith, inSlot: slot.live.id) }
        guard problem == nil, let now = openSlot else { return }
        loads[slot.exercise.id] = load
        if mode == .logging, draft == opened, now.live.sets.isEmpty {
            open(now)
        } else {
            opening += 1
        }
    }

    /// A drop after the set or the drop before: last time's same drop if there was
    /// one, else about a fifth easier, with the set's count. The card turns to it.
    func addDrop() {
        guard let slot = openSlot, slot.exercise.allowsDropSets else { return }
        commitTyping()
        let index = draft.drops.count
        let lastTimeDrops = lastTime(selected)?.drops ?? []
        let drop = index < lastTimeDrops.count
            ? lastTimeDrops[index]
            : Drop(
                weight: RulesEngine.dropStart(
                    after: draft.drops.last?.weight ?? draft.weight, step: step(for: slot), load: slot.exercise.load
                ),
                count: draft.drops.last?.count ?? draft.count
            )
        draft.drops.append(drop)
        turn(to: index)
    }

    /// Removes the drop on the card, and turns to the one before it or the set.
    func removeOpenDrop() {
        guard let index = openDrop else { return }
        dropTyping()
        openDrop = nil
        draft.drops.remove(at: index)
        turn(to: index > 0 ? index - 1 : nil)
    }

    /// Shows a drop's numbers on the card, or the set's own.
    func turn(to drop: Int?) {
        commitTyping()
        openDrop = drop
        opening += 1
    }

    // MARK: Rest

    /// Starts the rest that follows a logged set, from the moment it was logged. So a
    /// session opened again is still in the same rest, unless that's over by now.
    private func startRest(after position: SetPosition) {
        endRest()
        // The engine counts a round by every set that's over, the skipped ones too.
        guard !isAddedLater, let set = loggedSet(position), let lift = slot(position)?.live.lift,
              let workout, position.block < workout.blocks.count,
              let window = engine.rest(
                after: SetPosition(block: position.block, slot: position.slot, set: lift.logged + lift.skipped),
                in: live.slots.map(\.lift), of: workout
              )
        else { return }
        var rest = Rest(
            started: set.loggedAt, clock: RestClock(window: window), after: position, next: next(after: position)
        )
        rest.update()
        guard rest.phase != .go else { return }
        self.rest = rest
        followRest()
    }

    /// Ends the rest early, or puts the sun back once it said Go.
    func endRest() {
        rest = nil
        restTimer?.cancel()
        restTimer = nil
        RestAlert.cancel()
    }

    /// Moves the rest on to OK to go, then to Go with its firm double tap. A rest
    /// that ran out while the app was away turns Go without one, since the
    /// notification has already said so.
    private func followRest() {
        restTimer = Task { [weak self] in
            while let wait = self?.rest.flatMap({ $0.clock.untilNextPhase(after: $0.elapsed(at: .now)) }) {
                try? await Task.sleep(for: .seconds(wait))
                guard !Task.isCancelled else { return }
                self?.rest?.update()
            }
            guard let rest = self?.rest, rest.goDate.timeIntervalSinceNow > -1 else { return }
            Haptics.play(.restOver)
        }
    }

    /// The rest's end as a notification, for when the app leaves the screen.
    func scheduleRestAlert(words: SessionWords) {
        guard let rest, rest.goDate > .now else { return }
        RestAlert.schedule(at: rest.goDate, title: words.restOver(next: rest.next.flatMap { slot($0) }))
    }

    // MARK: Ending

    func finish() async {
        endRest()
        do {
            try await database.finishSession(live.id, at: .now)
            isClosed = true
        } catch {
            problem = "The session didn't save: \(error.localizedDescription)"
        }
    }

    /// Back to the tab you came from, keeping the session open; with nothing
    /// logged it's dropped.
    func leave() async {
        endRest()
        guard isStarted else {
            isClosed = true
            return
        }
        do {
            isLeftOpen = try await !database.leaveSession(live.id)
        } catch {
            problem = "That didn't save: \(error.localizedDescription)"
        }
        isClosed = true
    }

    // MARK: Helpers

    private func write(_ change: (AppDatabase) async throws -> LiveSession) async {
        do {
            live = try await change(database)
            rebuildSlots()
            // A lift skipped or put off during the rest isn't next any more, and a
            // rest that leads to nothing is over.
            if let last = rest?.after {
                rest?.next = next(after: last)
                if rest?.next == nil { endRest() }
            }
            problem = nil
        } catch SessionError.notNext {
            // A button tapped twice: the first tap logged it.
        } catch {
            problem = "That didn't save: \(error.localizedDescription)"
        }
    }

    /// Pairs each stored slot with the plan and a suggestion. The history doesn't
    /// change during a session, so a suggestion holds while its lift stays the same.
    private func rebuildSlots() {
        let previous = slots
        slots = live.slots.enumerated().compactMap { number, liveSlot in
            guard let exercise = program.exercise(liveSlot.exercise) else { return nil }
            let planned = workout.flatMap { workout -> Slot? in
                guard liveSlot.block < workout.blocks.count else { return nil }
                let block = workout.blocks[liveSlot.block]
                guard liveSlot.slot < block.slots.count else { return nil }
                // A plan changed since the session started may have another lift there.
                let planned = block.slots[liveSlot.slot]
                return planned.exercise == exercise.id || planned.swaps.contains(exercise.id) ? planned : nil
            }
            let same = previous.first {
                $0.position == (liveSlot.block, liveSlot.slot)
                    && $0.exercise.id == exercise.id && $0.live.loadedWith == liveSlot.loadedWith
            }
            return SessionSlot(
                live: liveSlot, exercise: exercise, planned: planned, number: number,
                suggestion: same?.suggestion
                    ?? suggestion(for: exercise, target: liveSlot.target, loadedWith: liveSlot.loadedWith)
            )
        }
    }

    private func suggestion(
        for exercise: Exercise, target: Target, loadedWith: Exercise.LoadedWith?
    ) -> Suggestion {
        engine.suggestion(
            for: exercise, target: target, week: week, step: steps[exercise.id] ?? exercise.defaultStep,
            loadedWith: loadedWith, history: history
        )
    }
}
