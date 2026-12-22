import CoreEngine
import DesignSystem
import DesignTokens
import SwiftUI

/// The ruler, opened at the last entry, in steps of 0.1 lb or kg. Tapping the
/// number types it instead.
struct BodyWeightSheet: View {
    private let unit: BodyWeightUnit
    /// The last entry, in pounds.
    private let start: Double?
    private let save: (Double) -> Void

    /// Where the ruler opens when nothing has been logged yet, in pounds.
    private static let firstGuess = 150.0
    /// A label every whole pound or kilogram: ten steps of 0.1.
    private static let labelEvery = 10

    /// In `unit`, as the ruler shows it.
    @State private var value: Double
    @State private var isTyping = false
    @State private var typed = ""
    @FocusState private var fieldFocused: Bool
    @Environment(\.dismiss) private var dismiss

    /// `start` and what `save` gets are in pounds, as stored; the sheet shows
    /// and takes `unit`.
    init(startingAt start: Double?, in unit: BodyWeightUnit, save: @escaping (Double) -> Void) {
        self.unit = unit
        self.start = start
        self.save = save
        _value = State(initialValue: unit.shown(start ?? Self.firstGuess))
    }

    var body: some View {
        VStack(spacing: Space.l) {
            Text("Body weight")
                .typeStyle(TypeScale.headline)
                .foregroundStyle(.ink)
                .accessibilityAddTraits(.isHeader)
            number
            Ruler(
                value: $value,
                in: unit.range,
                step: BodyWeightUnit.step,
                labelEvery: Self.labelEvery,
                accessibilityName: "Body weight in \(unit.spoken)",
                label: { "\(Int($0.rounded()))" }
            )
            Button("Save \(oneDecimal(isTyping ? typedWeight ?? value : value)) \(unit.symbol)") {
                commitTyping()
                save(unit.pounds(value, keeping: start))
                dismiss()
            }
            .medallion(.main, .icon(.logSet))
        }
        .padding(.horizontal, Space.inset)
        .padding(.vertical, Space.xl)
        .presentationDetents([.medium])
        .presentationBackground(.surface)
        .onChange(of: fieldFocused) { _, focused in
            if !focused { commitTyping() }
        }
    }

    /// The whole number large and the tenth smaller, as on the live session.
    @ViewBuilder
    private var number: some View {
        if isTyping {
            TextField(unit.spoken.capitalized, text: $typed)
                .keyboardType(.decimalPad)
                .focused($fieldFocused)
                .multilineTextAlignment(.center)
                .typeStyle(TypeScale.numberTyping)
                .foregroundStyle(.ink)
                .padding(.horizontal, Space.m)
                .background(.fieldTyping, in: RoundedRectangle(cornerRadius: Radius.field, style: .continuous))
                .fixedSize()
                .selectsAllWhenFocused()
                .onSubmit(commitTyping)
        } else {
            Button {
                typed = oneDecimal(value)
                isTyping = true
                fieldFocused = true
            } label: {
                let parts = oneDecimal(value).split(separator: ".")
                HStack(alignment: .firstTextBaseline, spacing: 0) {
                    Text(parts.first.map(String.init) ?? "")
                        .typeStyle(TypeScale.number)
                    if parts.count > 1 {
                        Text("." + parts[1])
                            .typeStyle(TypeScale.numberFraction)
                    }
                    Text(" \(unit.symbol)")
                        .typeStyle(TypeScale.body)
                        .foregroundStyle(.inkSoft)
                }
                .foregroundStyle(.ink)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(oneDecimal(value)) \(unit.spoken)")
            .accessibilityHint("Type a weight instead")
        }
    }

    /// The number typed so far, kept on the ruler's scale; nil if it isn't one.
    private var typedWeight: Double? {
        let cleaned = typed.replacingOccurrences(of: ",", with: ".")
        guard let number = Double(cleaned), number.isFinite else { return nil }
        let clamped = min(max(number, unit.range.lowerBound), unit.range.upperBound)
        return (clamped / BodyWeightUnit.step).rounded() * BodyWeightUnit.step
    }

    private func commitTyping() {
        guard isTyping else { return }
        isTyping = false
        if let typedWeight { value = typedWeight }
    }

    /// "170.6": always one decimal, the ruler's step.
    private func oneDecimal(_ weight: Double) -> String {
        weight.formatted(.number.precision(.fractionLength(1)).grouping(.never).locale(Locale(identifier: "en_US_POSIX")))
    }
}
