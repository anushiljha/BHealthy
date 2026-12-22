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
    /// The plan's slot, for its cue. Nil while another lift is swapped in.
    let planSlot: Slot?
    /// Its place among the workout's lifts, from 0.
    let number: Int
    let suggestion: Suggestion

    var position: (block: Int, slot: Int) { (live.block, live.slot) }

    /// "A1": the block's letter and the slot's place in it.
    var tag: String {
        "\(Workout.blockLetter(live.block))\(live.slot + 1)"
    }
}

/// The live session: what's logged, the set that's open and the rest running.
/// Every set is saved the moment it's logged; the store keeps the latest copy
/// the database hands back. Until you start, the session is only here.
@Observable
final class SessionStore: Identifiable {
    enum Mode: Equatable {
        /// The open set's numbers are being set, before logging or to fix them.
        case editing
        /// The open set is logged: RIR and a note.
        case logged
    }

    /// Which number the ruler moves.
    enum Field: Hashable {
        case weight, count
        case dropWeight(Int), dropCount(Int)
    }

    /// The open set's numbers before they're saved.
    struct Draft: Equatable {
        var weight: Double
        var count: Int
        var drops: [Drop]
    }

    struct Rest: Equatable {
        let id = UUID()
        let started: Date
        var clock: RestClock
        /// The set it follows, and the one it leads to, if any is left.
        let after: SetPosition
        var next: SetPosition?

        var goDate: Date {
            started.addingTimeInterval(Double(clock.goAfter))
        }
    }

    /// What the main button does now.
    enum MainAction: Equatable {
        case log(SetPosition)
        case save(SetPosition)
        case next(SetPosition)
        case finish
    }

    /// Stays the same as the session is saved, so the screen showing it does too.
    let id = UUID()

    let program: Program
    let engine: RulesEngine
    let workout: Workout?
    let week: PlanWeek
    let order: [SetPosition]
    private(set) var live: LiveSession
    /// What starting saves, with the skips made on the list. Nil once it's saved.
    private var unsaved: SessionStart?
    private(set) var slots: [SessionSlot] = []
    /// Your weight steps at this session's gym, where they aren't the plan's.
    private(set) var steps: [String: Double]

    private(set) var selected: SetPosition
    private(set) var mode = Mode.editing
    var draft = Draft(weight: 0, count: 0, drops: [])
    var field = Field.weight
    /// The number being typed, and its text so far. It lives here rather than
    /// in the band so that logging takes a number still being typed.
    private(set) var typing: Field?
    var typed = ""
    private(set) var rest: Rest?
    /// False until the rest reaches the bottom of its window; the next set
    /// pulses "up next" from then on.
    private(set) var restAllowsNext = true
    /// Set when Finish saved the session or Back left it, so the screen closes.
    private(set) var isClosed = false
    private(set) var problem: String?
    /// Bumped to ask the braid to scroll to the open set.
    private(set) var scrollRequest = 0
    /// The set logged last, whose island rises when its row first shows.
    private(set) var justLogged: SetPosition?

    private let database: AppDatabase
    private let history: [LoggedSession]
    private var restTimer: Task<Void, Never>?

    /// Reads the open session and what it needs: nil when none is open.
    static func load(database: AppDatabase, program: Program) async throws -> SessionStore? {
        guard let live = try await database.liveSession() else { return nil }
        let now = try await database.todaySnapshot()
        return SessionStore(
            program: program.applying(keptSwaps: now.keptSwaps, gym: live.gym), database: database, live: live,
            history: now.finished.map(\.logged), steps: now.weightSteps[live.gym] ?? [:]
        )
    }

    /// A session to look over and change before `begin()` saves it.
    convenience init(
        starting start: SessionStart, program: Program, database: AppDatabase,
        history: [LoggedSession], steps: [String: Double]
    ) {
        self.init(
            program: program, database: database, live: LiveSession(before: start), history: history, steps: steps
        )
        unsaved = start
    }

    init(program: Program, database: AppDatabase, live: LiveSession, history: [LoggedSession], steps: [String: Double]) {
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

        var planned: [[Int]] = []
        for slot in live.slots {
            while planned.count <= slot.block { planned.append([]) }
            while planned[slot.block].count <= slot.slot { planned[slot.block].append(0) }
            planned[slot.block][slot.slot] = slot.plannedSets.high
        }
        self.order = RulesEngine.setOrder(plannedSets: planned)
        self.selected = order.first ?? SetPosition(block: 0, slot: 0, set: 1)

        rebuildSlots()
        open(next(after: lastLogged) ?? order.last ?? selected)
    }

    // MARK: Reading the session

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

    /// Whether a set is passed over. A slot's last sets are the skipped ones.
    func isSkipped(_ position: SetPosition) -> Bool {
        guard let slot = slot(position), !isLogged(position) else { return false }
        return position.set > slot.live.plannedSets.high - slot.live.skippedSets
    }

    /// The first set neither logged nor skipped, in workout order.
    var frontier: SetPosition? {
        order.first { !isLogged($0) && !isSkipped($0) }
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

    /// The set logged last, by the clock.
    private var lastLogged: SetPosition? {
        live.slots.flatMap { slot in
            slot.sets.map { (at: $0.loggedAt, position: SetPosition(block: slot.block, slot: slot.slot, set: $0.number)) }
        }
        .max { $0.at < $1.at }?
        .position
    }

    /// The lift you're at: the one whose next set is open, else the one that comes
    /// next. Nil once nothing is left.
    var here: SessionSlot? {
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

    /// Last time's final set of the slot's exercise: what island sizes compare with.
    func islandReference(_ slot: SessionSlot) -> Double {
        if let last = slot.suggestion.lastTime?.sets.last {
            return slot.exercise.load.volume(weight: last.weight, count: last.count)
        }
        if let first = slot.live.sets.first {
            return slot.exercise.load.volume(weight: first.weight, count: first.count)
        }
        return 0
    }

    func result(weight: Double, count: Int, at position: SetPosition) -> SetResult? {
        guard let slot = slot(position) else { return nil }
        return RulesEngine.result(
            weight: weight, count: count, target: slot.live.target, load: slot.exercise.load,
            lastTime: lastTime(position)
        )
    }

    /// Superset letters done so far: every set of the block logged.
    func loggedFraction(ofBlock block: Int) -> Double {
        let sets = order.filter { $0.block == block }
        guard !sets.isEmpty else { return 0 }
        return Double(sets.filter(isLogged).count) / Double(sets.count)
    }

    var mainAction: MainAction {
        switch mode {
        case .editing:
            return isLogged(selected) ? .save(selected) : .log(selected)
        case .logged:
            if let next = next(after: selected) { return .next(next) }
            return .finish
        }
    }

    /// The set that pulses "up next": the one after the set just logged,
    /// once the rest allows.
    func isUpNext(_ position: SetPosition) -> Bool {
        guard mode == .logged, restAllowsNext, !isLogged(position) else { return false }
        return next(after: selected) == position
    }

    // MARK: The warm-up

    var warmup: Warmup? {
        workout?.warmup.flatMap { program.warmup($0) }
    }

    /// The lighter sets that end the warm-up when you start with `slot`.
    func lighterSets(for slot: SessionSlot) -> [RampSet] {
        guard let workout else { return [] }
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
        guard var start = unsaved else {
            await write { try await $0.skipSets(count, inSlot: slot.live.id) }
            return
        }
        guard let index = start.slots.firstIndex(where: { $0.block == slot.live.block && $0.slot == slot.live.slot })
        else { return }
        start.slots[index].skippedSets = count
        unsaved = start
        live = LiveSession(before: start)
        rebuildSlots()
    }

    /// Ends a lift's wait, since you went to it yourself.
    func stopWaiting(_ slot: SessionSlot) async {
        guard slot.live.isPutOff else { return }
        await write { try await $0.setPutOff(false, inSlot: slot.live.id) }
    }

    // MARK: Opening a set

    /// Opens `position`'s band. A set further on than its slot's next one
    /// opens the slot's next, since a slot's sets are logged in order.
    func open(_ position: SetPosition) {
        guard let slot = slot(position) else { return }
        typing = nil
        let target = position.set > slot.live.sets.count + 1
            ? SetPosition(block: position.block, slot: position.slot, set: slot.live.sets.count + 1)
            : position
        selected = target
        field = .weight
        if let set = loggedSet(target) {
            mode = .logged
            draft = Draft(weight: set.weight, count: set.count, drops: set.drops)
        } else {
            mode = .editing
            let start = RulesEngine.start(
                setNumber: target.set, suggestion: slot.suggestion, earlier: slot.live.loggedSets, target: slot.live.target
            )
            draft = Draft(weight: start.weight, count: start.count, drops: [])
        }
        scrollRequest += 1
    }

    /// Back to editing a logged set's numbers.
    func editNumbers() {
        guard loggedSet(selected) != nil else { return }
        mode = .editing
        field = .weight
    }

    // MARK: Typing a number

    /// The most a weight can be, typed or on the ruler.
    static let maxWeight = 1000.0

    /// Opens the keyboard on `field`, starting from `text`.
    func startTyping(_ field: Field, text: String) {
        commitTyping()
        self.field = field
        typed = text
        typing = field
    }

    /// Takes the typed number, kept to what the ruler allows. Anything that
    /// isn't a number leaves the old one in place.
    func commitTyping() {
        guard let field = typing else { return }
        typing = nil
        let cleaned = typed.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces)
        guard let value = Double(cleaned), value.isFinite, value >= 0 else { return }
        let weight = min(value, Self.maxWeight)
        let count = Int(min(value, Self.maxCount).rounded())
        switch field {
        case .weight:
            draft.weight = weight
        case .count:
            draft.count = count
        case .dropWeight(let index):
            guard draft.drops.indices.contains(index) else { return }
            draft.drops[index].weight = weight
        case .dropCount(let index):
            guard draft.drops.indices.contains(index) else { return }
            draft.drops[index].count = count
        }
    }

    /// More than any count: the longest ruler, for steps, ends at 5,000.
    private static let maxCount = 100_000.0

    func step(for slot: SessionSlot) -> Double {
        steps[slot.exercise.id] ?? slot.exercise.defaultStep
    }

    // MARK: The main button

    func performMain() async {
        commitTyping()
        switch mainAction {
        case .log: await logSelected()
        case .save: await saveSelected()
        case .next(let position): open(position)
        case .finish: break  // The main button holds to finish instead.
        }
    }

    private func logSelected() async {
        let position = selected
        guard let slot = slot(position) else { return }
        let draft = self.draft
        await write {
            try await $0.logSet(inSlot: slot.live.id, weight: draft.weight, count: draft.count, drops: draft.drops, at: .now)
        }
        guard isLogged(position) else { return }
        justLogged = position
        mode = .logged
        Haptics.play(roundDone(position) ? .supersetDone : .setLogged)
        startRest(after: position)
    }

    private func saveSelected() async {
        guard let set = loggedSet(selected) else { return }
        let draft = self.draft
        await write { try await $0.updateSet(set.id, weight: draft.weight, count: draft.count, drops: draft.drops) }
        mode = .logged
    }

    /// Whether logging `position` finished a round of a superset.
    private func roundDone(_ position: SetPosition) -> Bool {
        let blockSlots = slots.filter { $0.live.block == position.block }
        guard blockSlots.count > 1 else { return false }
        return blockSlots.allSatisfy { $0.live.lift.isFinished || $0.live.sets.count >= position.set }
    }

    // MARK: After logging

    /// Picks reps left in the tank; picking the same again clears it.
    func pickRIR(_ rir: Int) async {
        guard let set = loggedSet(selected) else { return }
        let value = set.rir == rir ? nil : rir
        await write { try await $0.setRIR(value, forSet: set.id) }
    }

    func saveNote(_ note: String) async {
        guard let set = loggedSet(selected) else { return }
        await write { try await $0.setNote(note, forSet: set.id) }
    }

    /// Removes the open set, logged by mistake, and opens the slot's next.
    func removeSelected() async {
        guard let set = loggedSet(selected) else { return }
        let position = selected
        await write { try await $0.removeSet(set.id) }
        if rest?.after == position { endRest() }
        open(position)
    }

    // MARK: The weight step and drops

    /// The ± pill: 5, 2.5, 1 and 0.5 lb in turn, kept per exercise and gym.
    func cycleStep() async {
        guard let slot = slot(selected) else { return }
        let current = step(for: slot)
        let index = Self.stepCycle.firstIndex(of: current).map { ($0 + 1) % Self.stepCycle.count } ?? 0
        let next = Self.stepCycle[index]
        steps[slot.exercise.id] = next
        Haptics.play(.stepChanged)
        do {
            try await database.setWeightStep(next, planStep: slot.exercise.defaultStep, exercise: slot.exercise.id, gym: live.gym)
        } catch {
            problem = "The weight step didn't save: \(error.localizedDescription)"
        }
    }

    static let stepCycle = [5.0, 2.5, 1.0, 0.5]

    /// A drop after the set or the drop before: last time's same drop if
    /// there was one, else about a fifth easier, with the set's count.
    func addDrop() {
        guard let slot = slot(selected), slot.exercise.allowsDropSets else { return }
        commitTyping()
        let index = draft.drops.count
        let before = draft.drops.last?.weight ?? draft.weight
        let lastTimeDrops = lastTime(selected)?.drops ?? []
        let drop = index < lastTimeDrops.count
            ? lastTimeDrops[index]
            : Drop(
                weight: RulesEngine.dropStart(after: before, step: step(for: slot), load: slot.exercise.load),
                count: draft.drops.last?.count ?? draft.count
            )
        draft.drops.append(drop)
        field = .dropWeight(index)
    }

    func removeDrop(_ index: Int) {
        commitTyping()
        guard draft.drops.indices.contains(index) else { return }
        draft.drops.remove(at: index)
        field = .weight
    }

    // MARK: Rest

    private func startRest(after position: SetPosition) {
        endRest()
        guard let workout, position.block < workout.blocks.count,
              let window = engine.rest(after: position, in: live.slots.map(\.lift), of: workout)
        else { return }
        rest = Rest(started: .now, clock: RestClock(window: window), after: position, next: next(after: position))
        scheduleRestTimer()
    }

    func addRest() {
        rest?.clock.add(seconds: Self.addedRest)
        scheduleRestTimer()
    }

    static let addedRest = 15

    func endRest() {
        rest = nil
        restAllowsNext = true
        restTimer?.cancel()
        restTimer = nil
        RestAlert.cancel()
    }

    /// Marks the bottom of the window, when the next set may start, and
    /// plays the firm double tap as the rest turns Go, while the screen is up.
    private func scheduleRestTimer() {
        restTimer?.cancel()
        guard let rest else { return }
        let id = rest.id
        let okWait = rest.started.addingTimeInterval(Double(rest.clock.okAfter)).timeIntervalSinceNow
        let goWait = rest.goDate.timeIntervalSinceNow
        restAllowsNext = okWait <= 0
        restTimer = Task { [weak self] in
            if okWait > 0 {
                try? await Task.sleep(for: .seconds(okWait))
                guard !Task.isCancelled else { return }
                self?.restReached(go: false, id: id)
            }
            guard goWait > 0 else { return }
            try? await Task.sleep(for: .seconds(goWait - max(0, okWait)))
            guard !Task.isCancelled else { return }
            self?.restReached(go: true, id: id)
        }
    }

    private func restReached(go: Bool, id: UUID) {
        guard rest?.id == id else { return }
        restAllowsNext = true
        if go { Haptics.play(.restOver) }
    }

    /// The rest's end as a notification, for when the app leaves the screen.
    func scheduleRestAlert(words: SessionWords) {
        guard let rest, rest.goDate > .now else { return }
        RestAlert.schedule(at: rest.goDate, title: words.restCaption(.go, next: rest.next.flatMap { slot($0) }))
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
            try await database.leaveSession(live.id)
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
            // A lift skipped or put off during the rest isn't next any more.
            if let last = rest?.after { rest?.next = next(after: last) }
            problem = nil
        } catch {
            problem = "That didn't save: \(error.localizedDescription)"
        }
    }

    /// Pairs each stored slot with the plan and a suggestion. The history doesn't
    /// change during a session, so a suggestion holds while its lift stays the same.
    private func rebuildSlots() {
        let previous = slots
        let counted = history.filter(\.counts)
        slots = live.slots.enumerated().compactMap { number, liveSlot in
            guard let exercise = program.exercise(liveSlot.exercise) else { return nil }
            let planSlot = workout.flatMap { workout -> Slot? in
                guard liveSlot.block < workout.blocks.count else { return nil }
                let block = workout.blocks[liveSlot.block]
                guard liveSlot.slot < block.slots.count else { return nil }
                return block.slots[liveSlot.slot].exercise == exercise.id ? block.slots[liveSlot.slot] : nil
            }
            let same = previous.first {
                $0.position == (liveSlot.block, liveSlot.slot)
                    && $0.exercise.id == exercise.id && $0.live.loadedWith == liveSlot.loadedWith
            }
            let suggestion = same?.suggestion ?? engine.suggestion(
                for: exercise,
                target: liveSlot.target,
                week: week,
                step: steps[exercise.id] ?? exercise.defaultStep,
                loadedWith: liveSlot.loadedWith,
                history: counted
            )
            return SessionSlot(
                live: liveSlot, exercise: exercise, planSlot: planSlot, number: number, suggestion: suggestion
            )
        }
    }
}
