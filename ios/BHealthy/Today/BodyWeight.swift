import CoreEngine
import DesignSystem
import DesignTokens
import Persistence
import SwiftUI

/// A weigh-in for today or an earlier day, as many as you like: the ruler, opened at
/// the last one, in steps of 0.1 lb or kg. Tapping the number types it instead. Under
/// it are the day's own, to take out a wrong one.
struct BodyWeightSheet: View {
    /// Every weigh-in, by day and then in the order they were logged.
    private let entries: [BodyWeightEntry]
    private let today: Day
    private let unit: BodyWeightUnit
    /// The last entry, in pounds.
    private let start: Double?
    private let save: (Double, Day) -> Void
    private let remove: (Int64) -> Void

    /// Where the ruler opens when nothing has been logged yet, in pounds.
    private static let firstGuess = 150.0
    /// A label every whole pound or kilogram: ten steps of 0.1.
    private static let labelEvery = 10
    /// The day's weigh-ins shown before they scroll.
    private static let rowsShown = 2

    @State private var day: Day
    /// In `unit`, as the ruler shows it.
    @State private var value: Double
    @State private var isTyping = false
    @State private var typed = ""
    @FocusState private var fieldFocused: Bool
    @Environment(\.dismiss) private var dismiss

    /// `entries` and what `save` gets are in pounds, as stored; the sheet shows
    /// and takes `unit`.
    init(
        entries: [BodyWeightEntry], today: Day, in unit: BodyWeightUnit,
        save: @escaping (Double, Day) -> Void, remove: @escaping (Int64) -> Void
    ) {
        let start = entries.last?.pounds
        self.entries = entries
        self.today = today
        self.unit = unit
        self.start = start
        self.save = save
        self.remove = remove
        _day = State(initialValue: today)
        _value = State(initialValue: unit.shown(start ?? Self.firstGuess))
    }

    var body: some View {
        VStack(spacing: Space.l) {
            Text("Body weight")
                .typeStyle(TypeScale.headline)
                .foregroundStyle(.ink)
                .accessibilityAddTraits(.isHeader)
            DayStrip(day: $day, today: today, marked: Set(entries.map(\.day)), markName: "Has a weigh-in")
                // Out to the sheet's own edges.
                .padding(.horizontal, -Space.inset)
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
                save(unit.pounds(value, keeping: start), day)
                dismiss()
            }
            .medallion(.main, .icon(.logSet), detail: day == today ? nil : "For \(TodayWords.date(day))")
            thatDay
        }
        .padding(.horizontal, Space.inset)
        .padding(.top, Space.xl)
        .frame(maxHeight: .infinity, alignment: .top)
        .presentationDetents([.fraction(0.72), .large])
        .presentationBackground(.surface)
        .onChange(of: fieldFocused) { _, focused in
            if !focused { commitTyping() }
        }
    }

    /// The picked day's weigh-ins, the first of which counts.
    @ViewBuilder
    private var thatDay: some View {
        let entries = self.entries.filter { $0.day == day }
        if !entries.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                if entries.count > 1 {
                    Text("The day's first counts toward your average.")
                        .typeStyle(TypeScale.footnote)
                        .foregroundStyle(.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(entries) { row($0) }
                    }
                }
                .scrollBounceBehavior(.basedOnSize)
                .frame(maxHeight: Sizes.touch * Double(min(entries.count, Self.rowsShown)))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func row(_ entry: BodyWeightEntry) -> some View {
        let weight = "\(oneDecimal(unit.shown(entry.pounds))) \(unit.symbol)"
        let isThatDay = Day.on(entry.loggedAt) == entry.day
        return HStack(spacing: Space.s) {
            Text(weight)
                .typeStyle(TypeScale.body)
                .foregroundStyle(.ink)
            Text(isThatDay ? entry.loggedAt.formatted(date: .omitted, time: .shortened) : "added later")
                .typeStyle(TypeScale.footnote)
                .foregroundStyle(.inkSoft)
            Spacer(minLength: 0)
            Button {
                remove(entry.id)
            } label: {
                Icon.delete.image()
                    .resizable()
                    .frame(width: Sizes.icon, height: Sizes.icon)
                    .foregroundStyle(.inkSoft)
                    .frame(width: Sizes.touch, height: Sizes.touch)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Remove \(weight)")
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
