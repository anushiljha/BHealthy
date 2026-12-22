/// A number being typed on the app's own pad. It starts from the number that was
/// there: the first digit replaces it, and with nothing typed it stays as it was.
public struct NumberEntry: Sendable, Equatable {
    public enum Key: Sendable, Hashable {
        case digit(Int)
        case point
        case delete
    }

    /// The most digits before the point, and after it: 0 for a count.
    private let wholeDigits: Int
    private let decimals: Int
    /// The number so far, as typed: "82.", "0.5", or nothing.
    public private(set) var text: String
    /// True until the first key, which starts the number over.
    public private(set) var isUntouched = true

    /// Starts from a weight in pounds, typed to a hundredth.
    public init(weight: Double) {
        wholeDigits = 3
        decimals = 2
        text = Self.text(weight)
    }

    /// Starts from a count. Reps stop at three digits; seconds, meters and steps
    /// run longer.
    public init(count: Int, kind: TargetKind) {
        wholeDigits = kind == .reps ? 3 : 5
        decimals = 0
        text = "\(max(0, count))"
    }

    public var takesPoint: Bool { decimals > 0 }

    /// The number typed, or nil when there's none and the old one stays.
    public var value: Double? {
        guard !isUntouched else { return nil }
        let parts = text.split(separator: ".", omittingEmptySubsequences: false)
        guard let first = parts.first, let whole = Int(first) else { return nil }
        guard parts.count > 1, let fraction = Int(parts[1]) else { return Double(whole) }
        let size = parts[1].reduce(1.0) { size, _ in size * 10 }
        return Double(whole) + Double(fraction) / size
    }

    /// Takes a key. One that doesn't fit, such as a second point or a digit too
    /// many, changes nothing.
    public mutating func press(_ key: Key) {
        var next = isUntouched ? "" : text
        switch key {
        case .delete:
            next = String(next.dropLast())
        case .point:
            guard takesPoint, !next.contains(".") else { return }
            next = (next.isEmpty ? "0" : next) + "."
        case .digit(let digit):
            guard (0...9).contains(digit) else { return }
            next = (next == "0" ? "" : next) + "\(digit)"
            let parts = next.split(separator: ".", omittingEmptySubsequences: false)
            guard parts[0].count <= wholeDigits, parts.count == 1 || parts[1].count <= decimals else { return }
        }
        text = next
        isUntouched = false
    }

    /// "82.5": at most two decimals, with no zeros left at the end.
    private static func text(_ weight: Double) -> String {
        let hundredths = Int((max(0, weight) * 100).rounded())
        let (whole, rest) = (hundredths / 100, hundredths % 100)
        if rest == 0 { return "\(whole)" }
        return rest % 10 == 0 ? "\(whole).\(rest / 10)" : "\(whole).\(rest < 10 ? "0" : "")\(rest)"
    }
}
