/// What a slot counts: reps, or seconds, meters or steps.
public enum TargetKind: String, Sendable, CaseIterable {
    case reps, seconds, meters, steps
}

/// A slot's target, such as 10–12 reps, with the two marks the rules use:
/// below `failsBelow` a set fails, and from `topFrom` it counts as the top.
public struct Target: Hashable, Sendable {
    public let kind: TargetKind
    public let range: IntRange

    public init(_ kind: TargetKind, _ range: IntRange) {
        self.kind = kind
        self.range = range
    }

    /// A set with a count below this fails. For a range it's the bottom; for
    /// one number it's 80% of it, rounded up (15 → 12).
    public var failsBelow: Int {
        guard range.isSingle else { return range.low }
        return Self.percent(80, of: range.low)
    }

    /// A set with at least this count reached the top. For a range it's the
    /// top; for one number it's 85% of it, rounded up (15 → 13).
    public var topFrom: Int {
        guard range.isSingle else { return range.high }
        return Self.percent(85, of: range.low)
    }

    public func isFailed(_ count: Int) -> Bool {
        count < failsBelow
    }

    public func reachesTop(_ count: Int) -> Bool {
        count >= topFrom
    }

    /// `percent`% of `value`, rounded up, in whole numbers so no floating-point
    /// error can tip a mark: ceil(a / b) is (a + b − 1) / b.
    private static func percent(_ percent: Int, of value: Int) -> Int {
        (value * percent + 99) / 100
    }
}
