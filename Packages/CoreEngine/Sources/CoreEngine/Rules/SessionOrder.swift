/// One lift of an open session, as far as the order needs it: its place in the
/// workout and how many of its sets are over.
public struct SessionLift: Sendable, Equatable {
    public let block: Int
    public let slot: Int
    /// The sets the session laid out: the top of the slot's planned sets.
    public let planned: Int
    public var logged: Int
    public var skipped: Int
    /// Waiting until every other lift is over.
    public var isPutOff: Bool

    public init(block: Int, slot: Int, planned: Int, logged: Int = 0, skipped: Int = 0, isPutOff: Bool = false) {
        self.block = block
        self.slot = slot
        self.planned = planned
        self.logged = logged
        self.skipped = skipped
        self.isPutOff = isPutOff
    }

    /// Every set is logged or skipped.
    public var isFinished: Bool {
        logged + skipped >= planned
    }

    /// The sets still to do.
    public var setsLeft: Int {
        max(0, planned - logged - skipped)
    }

    /// Where the lift stands, for its line in the whole-workout list.
    public var state: State {
        if isFinished { return logged > 0 ? .finished : .skipped }
        if logged + skipped > 0 { return .halfDone(setsLeft: setsLeft) }
        return isPutOff ? .putOff : .toDo
    }

    public enum State: Sendable, Equatable {
        case toDo
        /// Under way, put off or not.
        case halfDone(setsLeft: Int)
        case putOff
        /// Every set is over, and at least one was logged.
        case finished
        /// Every set was passed over.
        case skipped
    }

    /// The set it's at. A skipped set keeps its number, so with one logged and
    /// one skipped this is set 3.
    public var nextSet: SetPosition {
        SetPosition(block: block, slot: slot, set: logged + skipped + 1)
    }
}

extension RulesEngine {
    /// The set to do after `last`, the one just logged or skipped, or nil when
    /// nothing is left. `lifts` are as they stand with `last` counted, and
    /// `last` is nil before the first set.
    ///
    /// It's the plan's order: round by round through a block, then the next
    /// block, with the lifts put off once everything else is over. A round goes
    /// on from the lift just done, so a pair started with its second lift keeps
    /// alternating.
    ///
    /// With lifts of two blocks half done, this goes back to the plan too. Whether
    /// it should follow you instead is still open in docs/specs/live-session.md.
    public static func nextSet(in lifts: [SessionLift], after last: SetPosition?) -> SetPosition? {
        let unfinished = lifts.filter { !$0.isFinished }
        let ready = unfinished.filter { !$0.isPutOff }
        let choices = ready.isEmpty ? unfinished : ready
        guard let block = choices.map(\.block).min() else { return nil }

        func rank(_ position: SetPosition) -> (Int, Int, Int) {
            let hadItsTurn = last.map { $0.block == block && position.slot <= $0.slot } ?? false
            return (position.set, hadItsTurn ? 1 : 0, position.slot)
        }
        return choices.filter { $0.block == block }.map(\.nextSet).min { rank($0) < rank($1) }
    }

    /// The set that comes once `lift`'s next one is logged: the island that waits in
    /// the sky while a set is open.
    public static func setAfter(_ lift: SessionLift, in lifts: [SessionLift]) -> SetPosition? {
        var lifts = lifts
        guard let index = lifts.firstIndex(where: { $0.block == lift.block && $0.slot == lift.slot }) else { return nil }
        lifts[index].logged += 1
        return nextSet(in: lifts, after: lift.nextSet)
    }

    /// `lifts` with `lift` put off until every other one is over. Once the only
    /// others left were waiting too, their wait ends, so putting one off always
    /// leads to another.
    public static func puttingOff(_ lift: SessionLift, in lifts: [SessionLift]) -> [SessionLift] {
        func isIt(_ other: SessionLift) -> Bool { other.block == lift.block && other.slot == lift.slot }
        let isAnyReady = lifts.contains { !isIt($0) && !$0.isFinished && !$0.isPutOff }
        return lifts.map { other in
            var other = other
            if isIt(other) {
                other.isPutOff = true
            } else if !isAnyReady {
                other.isPutOff = false
            }
            return other
        }
    }

    /// Rest in seconds after `last`, the set just logged, or nil when nothing is
    /// left. `lifts` are as they stand with it counted.
    ///
    /// The short rest is for going on to a partner in the same round. Everything
    /// else gets the rest after a round: a new round, a new block, and a lift
    /// whose partner is finished, skipped or put off.
    public func rest(after last: SetPosition, in lifts: [SessionLift], of workout: Workout) -> IntRange? {
        guard let next = Self.nextSet(in: lifts, after: last) else { return nil }
        let rest = workout.blocks[last.block].rest ?? program.rest

        func isPutOff(_ position: SetPosition) -> Bool {
            lifts.contains { $0.block == position.block && $0.slot == position.slot && $0.isPutOff }
        }
        // A partner put off comes back on its own later, not as part of the round.
        let sameRound = next.block == last.block && next.set <= last.set && isPutOff(next) == isPutOff(last)
        return sameRound ? rest.withinRound : rest.afterRound
    }
}
