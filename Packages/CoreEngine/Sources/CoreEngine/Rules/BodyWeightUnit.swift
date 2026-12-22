/// What body weight is shown and typed in. Entries and the goal stay stored in
/// pounds, so changing the unit changes no history. Lifts are always in pounds.
public enum BodyWeightUnit: String, Sendable, CaseIterable {
    case pounds = "lb"
    case kilograms = "kg"

    /// The smallest change shown or typed, in either unit.
    public static let step = 0.1

    /// "lb" or "kg", as it's written beside a number and stored.
    public var symbol: String { rawValue }

    /// The weights that can be entered. Whole numbers at both ends keep the
    /// ruler's labels on whole ones, and the kilograms fit inside the pounds.
    public var range: ClosedRange<Double> {
        switch self {
        case .pounds: 50...600
        case .kilograms: 23...272
        }
    }

    /// A stored weight in this unit, to a tenth.
    public func shown(_ pounds: Double) -> Double {
        Self.tenth(pounds * perPound)
    }

    /// A weight shown or typed in this unit, as the pounds to store.
    ///
    /// They aren't rounded, so it reads back as the same tenth. A number that
    /// still reads as `original` did gives back exactly those pounds, so saving
    /// without a change never nudges a weight: 180.5 lb reads as 81.9 kg, and
    /// 81.9 kg on its own is nearer 180.6 lb.
    public func pounds(_ shown: Double, keeping original: Double? = nil) -> Double {
        let entered = Self.tenth(shown)
        if let original, self.shown(original) == entered { return original }
        return entered / perPound
    }

    /// This unit in one pound. The kilogram's is exact by definition.
    private var perPound: Double {
        switch self {
        case .pounds: 1
        case .kilograms: 0.453_592_37
        }
    }

    private static func tenth(_ value: Double) -> Double {
        (value * 10).rounded() / 10
    }
}
