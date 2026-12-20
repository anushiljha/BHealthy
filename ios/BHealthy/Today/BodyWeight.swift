import CoreEngine
import DesignSystem
import DesignTokens
import Persistence
import SwiftUI

/// Today's body-weight row: today's entry or the last one, and Log or Edit.
struct BodyWeightRow: View {
    let latest: BodyWeightEntry?
    let today: Day
    let open: () -> Void

    private var loggedToday: Bool {
        latest?.day == today
    }

    private var detail: String {
        guard let latest else { return "Not logged yet" }
        if loggedToday { return "\(pounds(latest.pounds)) lb · logged today" }
        return "Last \(pounds(latest.pounds)) lb, \(latest.day.spoken(from: today))"
    }

    var body: some View {
        HStack(spacing: Space.m) {
            Icon.bodyWeight.image()
                .resizable()
                .frame(width: Sizes.icon, height: Sizes.icon)
                .foregroundStyle(.inkSoft)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Space.xxs) {
                Text("Body weight")
                    .typeStyle(TypeScale.body)
                    .foregroundStyle(.ink)
                Text(detail)
                    .typeStyle(TypeScale.footnote)
                    .foregroundStyle(.inkSoft)
                    .lineLimit(1)
            }
            .accessibilityElement(children: .combine)
            Spacer(minLength: Space.s)
            Button(loggedToday ? "Edit" : "Log", action: open)
                .medallion(.small, .icon(.add))
                .accessibilityLabel(loggedToday ? "Edit today's body weight" : "Log body weight")
        }
        .padding(.leading, Space.l)
        .padding([.vertical, .trailing], Space.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.surface, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
    }
}

/// The ruler, opened at the last entry, in steps of 0.1 lb. Tapping the
/// number types it instead.
struct BodyWeightSheet: View {
    let save: (Double) -> Void

    /// Where the ruler opens when nothing has been logged yet.
    static let firstGuess = 150.0
    static let range = 50.0...600.0
    static let step = 0.1
    /// A label every pound: ten steps of 0.1 lb.
    static let labelEvery = 10

    @State private var value: Double
    @State private var isTyping = false
    @State private var typed = ""
    @FocusState private var fieldFocused: Bool
    @Environment(\.dismiss) private var dismiss

    init(startingAt start: Double?, save: @escaping (Double) -> Void) {
        self.save = save
        _value = State(initialValue: start ?? Self.firstGuess)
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
                in: Self.range,
                step: Self.step,
                labelEvery: Self.labelEvery,
                accessibilityName: "Body weight in pounds",
                label: { "\(Int($0.rounded()))" }
            )
            Button("Save \(oneDecimal(value)) lb") {
                commitTyping()
                save(value)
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

    /// The whole pounds large and the tenth smaller, as on the live session.
    @ViewBuilder
    private var number: some View {
        if isTyping {
            TextField("Pounds", text: $typed)
                .keyboardType(.decimalPad)
                .focused($fieldFocused)
                .multilineTextAlignment(.center)
                .typeStyle(TypeScale.numberTyping)
                .foregroundStyle(.ink)
                .padding(.horizontal, Space.m)
                .background(.fieldTyping, in: RoundedRectangle(cornerRadius: Radius.field, style: .continuous))
                .fixedSize()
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
                    Text(" lb")
                        .typeStyle(TypeScale.body)
                        .foregroundStyle(.inkSoft)
                }
                .foregroundStyle(.ink)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(oneDecimal(value)) pounds")
            .accessibilityHint("Type a weight instead")
        }
    }

    /// Takes a typed number, kept on the ruler's scale.
    private func commitTyping() {
        guard isTyping else { return }
        isTyping = false
        let cleaned = typed.replacingOccurrences(of: ",", with: ".")
        guard let typedValue = Double(cleaned) else { return }
        let clamped = min(max(typedValue, Self.range.lowerBound), Self.range.upperBound)
        value = (clamped / Self.step).rounded() * Self.step
    }

    /// "170.6": always one decimal, the ruler's step.
    private func oneDecimal(_ pounds: Double) -> String {
        pounds.formatted(.number.precision(.fractionLength(1)).grouping(.never).locale(Locale(identifier: "en_US_POSIX")))
    }
}
