/// The weights a wheel stops at: one every step from 0 up, and a weight typed
/// between two of them, which keeps its place.
public struct WheelStops: Sendable, Equatable {
    public let step: Double
    /// The weight between two stops, if there is one, and the place it takes.
    private let extra: (value: Double, index: Int)?
    private let steps: Int

    /// - Parameters:
    ///   - top: the heaviest stop, reached only if it's a whole number of steps.
    ///   - value: the weight the wheel opens at.
    public init(step: Double, upTo top: Double, openingAt value: Double) {
        precondition(step > 0, "A wheel needs a step above 0.")
        self.step = step
        steps = max(0, Int((top / step + Self.tolerance).rounded(.down)))
        let below = Int((value / step + Self.tolerance).rounded(.down))
        let isOnAStop = abs(value - Double(below) * step) < Self.tolerance && below <= steps
        extra = value > 0 && !isOnAStop ? (value, min(below, steps) + 1) : nil
    }

    public var count: Int {
        steps + 1 + (extra == nil ? 0 : 1)
    }

    /// The weight at a stop, from 0 at the first.
    public func value(at index: Int) -> Double {
        let index = min(max(index, 0), count - 1)
        guard let extra, index >= extra.index else { return Double(index) * step }
        return index == extra.index ? extra.value : Double(index - 1) * step
    }

    /// The stop closest to a weight.
    public func index(of value: Double) -> Int {
        let guess = Int((max(0, value) / step).rounded(.down))
        let near = (guess - 1...guess + 2).map { min(max($0, 0), count - 1) }
        return near.min { abs(self.value(at: $0) - value) < abs(self.value(at: $1) - value) } ?? 0
    }

    private static let tolerance = 1e-6

    public static func == (lhs: WheelStops, rhs: WheelStops) -> Bool {
        lhs.step == rhs.step && lhs.steps == rhs.steps
            && lhs.extra?.value == rhs.extra?.value && lhs.extra?.index == rhs.extra?.index
    }
}
