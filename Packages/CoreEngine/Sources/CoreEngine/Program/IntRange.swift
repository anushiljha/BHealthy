/// A number or a `[min, max]` pair, the way a plan writes "3 × 10–12".
///
/// Sets, targets, RIR, rest and week numbers all use it. A single number is
/// stored as a range from that number to itself, and remembers that it was
/// written alone, because a one-number target follows its own rule.
public struct IntRange: Hashable, Sendable {
    public let low: Int
    public let high: Int
    /// True when the plan wrote one number instead of a pair.
    public let isSingle: Bool

    public init(_ value: Int) {
        low = value
        high = value
        isSingle = true
    }

    public init(_ low: Int, _ high: Int) {
        precondition(low <= high, "A range's low end can't be above its high end.")
        self.low = low
        self.high = high
        isSingle = false
    }

    public func contains(_ value: Int) -> Bool {
        low <= value && value <= high
    }

    /// Both ends lowered to `cap` where they are above it, as a week's
    /// `max_sets` does to a slot's sets.
    func capped(at cap: Int) -> IntRange {
        if isSingle {
            return IntRange(Swift.min(low, cap))
        }
        return IntRange(Swift.min(low, cap), Swift.min(high, cap))
    }
}

extension IntRange: Decodable {
    public init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let value = try? container.decode(Int.self) {
            self.init(value)
            return
        }
        let pair = try container.decode([Int].self)
        guard pair.count == 2, pair[0] <= pair[1] else {
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "Expected a number or a [min, max] pair."
            )
        }
        self.init(pair[0], pair[1])
    }
}
