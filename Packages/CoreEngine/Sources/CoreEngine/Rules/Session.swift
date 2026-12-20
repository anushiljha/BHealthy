/// Where a set sits in a workout: block 0 is superset A, slot 1 in it is A2,
/// and sets count from 1.
public struct SetPosition: Hashable, Sendable, CustomStringConvertible {
    public let block: Int
    public let slot: Int
    public let set: Int

    public init(block: Int, slot: Int, set: Int) {
        self.block = block
        self.slot = slot
        self.set = set
    }

    public var description: String {
        "\(Place.blockLetter(block))\(slot + 1) set \(set)"
    }
}

/// Where a set opens on the band: the weight and count to start from, and
/// last time's same set, shown as the ghost numbers.
public struct SetStart: Sendable, Equatable {
    /// 0 when there's nothing to go on yet: the first time at an exercise.
    public let weight: Double
    public let count: Int
    /// Last time's set with the same number, if last time had one.
    public let lastTime: LoggedSet?

    public init(weight: Double, count: Int, lastTime: LoggedSet?) {
        self.weight = weight
        self.count = count
        self.lastTime = lastTime
    }
}

/// How a set compares with last time's same set, for the line under the
/// numbers and the flag on its island.
public enum SetResult: Sendable, Equatable {
    /// Below the target's fail mark, such as 7 reps on a target of 8–12.
    case failed(below: Int)
    /// Heavier than last time, or less help on an assist machine.
    case harder(byPounds: Double)
    /// Lighter than last time, or more help on an assist machine.
    case easier(byPounds: Double)
    /// The same weight, more reps than last time, and at the top of the target.
    case topOfRange(moreReps: Int)
    /// The same weight and more reps than last time.
    case moreReps(Int)
    case ties
    case fewerReps(Int)
    /// Nothing to compare with: no set with this number last time.
    case firstTime
    /// Nothing to compare with, and at the top of the target already.
    case firstTimeAtTop

    /// Whether the set earns the flag on its island.
    public var beatsLastTime: Bool {
        switch self {
        case .harder, .topOfRange, .moreReps: true
        default: false
        }
    }
}

extension RulesEngine {
    /// Every set the session lays out, in the order it does them: each block
    /// round by round, each round through the block's slots in order. A slot
    /// with fewer sets drops out of the later rounds. `plannedSets[block][slot]`
    /// is the top of that slot's planned sets.
    public static func setOrder(plannedSets: [[Int]]) -> [SetPosition] {
        var order: [SetPosition] = []
        for (block, slots) in plannedSets.enumerated() {
            let rounds = slots.max() ?? 0
            guard rounds > 0 else { continue }
            for round in 1...rounds {
                for (slot, sets) in slots.enumerated() where sets >= round {
                    order.append(SetPosition(block: block, slot: slot, set: round))
                }
            }
        }
        return order
    }

    /// Where set `number` (from 1) of a slot opens, given the slot's
    /// suggestion and the sets already logged at it today.
    ///
    /// The weight follows the rules engine spec's "Within a session": the
    /// suggestion for the first set, then the set before. The count is last
    /// time's same set, else the set before, else the bottom of the target,
    /// so the ruler opens where you're likely to land.
    public static func start(
        setNumber number: Int,
        suggestion: Suggestion,
        earlier: [LoggedSet],
        target: Target
    ) -> SetStart {
        let lastSets = suggestion.lastTime?.sets ?? []
        let lastTime = number >= 1 && number <= lastSets.count ? lastSets[number - 1] : nil
        let weight = suggestion.startingWeight(after: earlier) ?? 0
        let count = lastTime?.count ?? earlier.last?.count ?? target.range.low
        return SetStart(weight: weight, count: count, lastTime: lastTime)
    }

    /// How `weight` × `count` compares with `lastTime`, in the order the band
    /// says it: a failed set first, then a change of weight, then reps.
    public static func result(
        weight: Double,
        count: Int,
        target: Target,
        load: Exercise.Load,
        lastTime: LoggedSet?
    ) -> SetResult {
        if target.isFailed(count) {
            return .failed(below: target.failsBelow)
        }
        guard let lastTime else {
            return target.reachesTop(count) ? .firstTimeAtTop : .firstTime
        }
        let change = weight - lastTime.weight
        if abs(change) > Self.weightTolerance {
            // On an assist machine, less weight means less help: harder.
            let harder = load == .assistance ? change < 0 : change > 0
            let pounds = (abs(change) * 100).rounded() / 100
            return harder ? .harder(byPounds: pounds) : .easier(byPounds: pounds)
        }
        let more = count - lastTime.count
        if more > 0 {
            return target.reachesTop(count) ? .topOfRange(moreReps: more) : .moreReps(more)
        }
        return more == 0 ? .ties : .fewerReps(-more)
    }

    /// Where a new drop opens: about 20% easier than the weight before it,
    /// rounded to the step and at least one step easier, which on an assist
    /// machine means more help.
    public static func dropStart(after weight: Double, step: Double, load: Exercise.Load) -> Double {
        Weights.easier(weight, byPercent: dropPercent, step: step, load: load)
    }

    /// How much easier a new drop opens, in percent.
    public static let dropPercent = 20

    /// Weights closer than this count as the same: a hundredth of a pound.
    static let weightTolerance = 0.005
}

extension Exercise.Load {
    /// The work a set did, which sizes its island on the braid: weight ×
    /// count where the weight is what you move, the count alone on bodyweight
    /// and assist machines, where the logged weight isn't.
    public func volume(weight: Double, count: Int) -> Double {
        switch self {
        case .total, .perHand: weight > 0 ? weight * Double(count) : Double(count)
        case .bodyweight, .assistance: Double(count)
        }
    }
}

/// The rest between two sets: a window from the plan, such as 30–45 s, plus
/// any time added with +15 s. It counts down to the top of the window, is fine
/// to end from the bottom, and counts up once it's over.
public struct RestClock: Sendable, Equatable {
    public enum Phase: Sendable, Equatable {
        /// Before the window's bottom.
        case resting
        /// Inside the window: fine to go.
        case okToGo
        /// Past the window's top.
        case go
    }

    /// Seconds, from the plan.
    public let window: IntRange
    /// Seconds added with +15 s, which moves both ends.
    public private(set) var added: Int

    public init(window: IntRange, added: Int = 0) {
        self.window = window
        self.added = added
    }

    /// Seconds from the set being logged to the window's bottom and top.
    public var okAfter: Int { window.low + added }
    public var goAfter: Int { window.high + added }

    public mutating func add(seconds: Int) {
        added += seconds
    }

    public func phase(after elapsed: Double) -> Phase {
        if elapsed < Double(okAfter) { return .resting }
        if elapsed < Double(goAfter) { return .okToGo }
        return .go
    }

    /// Whole seconds left until the top, rounded up so the display reaches 0
    /// as the rest turns Go. Negative once it's over: how long past.
    public func secondsLeft(after elapsed: Double) -> Int {
        let left = Double(goAfter) - elapsed
        return left > 0 ? Int(left.rounded(.up)) : -Int((-left).rounded(.down))
    }

    /// How much of the ring is still full, from 1 down to 0 at the top.
    public func remainingFraction(after elapsed: Double) -> Double {
        guard goAfter > 0 else { return 0 }
        return min(1, max(0, 1 - elapsed / Double(goAfter)))
    }
}
