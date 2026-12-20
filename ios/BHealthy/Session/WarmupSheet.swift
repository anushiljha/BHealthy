import CoreEngine
import DesignSystem
import DesignTokens
import SwiftUI

/// The workout's warm-up as a checklist: a row to tick per item, with its
/// dose and cue, then the ramp-up sets on the first exercise with the weights
/// the engine works out. Nothing here is logged as a set.
struct WarmupSheet: View {
    let store: SessionStore
    let words: SessionWords

    @Environment(\.dismiss) private var dismiss

    private var allDone: Bool {
        store.warmupDone.count >= store.warmupTotal
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.l) {
                if let warmup = store.warmup {
                    VStack(alignment: .leading, spacing: Space.xxs) {
                        Text(warmup.name)
                            .typeStyle(TypeScale.title)
                            .foregroundStyle(.ink)
                            .accessibilityAddTraits(.isHeader)
                        if let minutes = warmup.minutes {
                            Text("About \(minutes) min")
                                .typeStyle(TypeScale.footnote)
                                .foregroundStyle(.inkSoft)
                        }
                    }
                    VStack(spacing: 0) {
                        ForEach(Array(warmup.items.enumerated()), id: \.offset) { index, item in
                            tickRow(
                                key: "item-\(index)",
                                title: item.name,
                                detail: [item.dose, item.cue].compactMap { $0 }.joined(separator: " · ")
                            )
                        }
                    }
                }
                let ramp = store.rampUp
                if !ramp.isEmpty, let first = store.slots.first {
                    VStack(alignment: .leading, spacing: 0) {
                        CardTag("Ramp-up sets · \(first.exercise.name)")
                            .padding(.bottom, Space.xs)
                        ForEach(Array(ramp.enumerated()), id: \.offset) { index, set in
                            tickRow(
                                key: "ramp-\(index)",
                                title: rampTitle(set),
                                detail: "\(set.percent)% of your first set"
                            )
                        }
                    }
                }
                Button(allDone ? "Warm-up done" : "Skip warm-up") { dismiss() }
                    .medallion(.secondary, .icon(allDone ? .logSet : .skip))
            }
            .padding(Space.inset)
        }
        .presentationDetents([.medium, .large])
        .presentationBackground(.surface)
    }

    /// "95 lb × 8", or "50% × 8" before there's a weight to work from.
    private func rampTitle(_ set: RampSet) -> String {
        guard let weight = set.weight else { return "\(set.percent)% × \(set.reps)" }
        return "\(pounds(weight)) lb × \(set.reps)"
    }

    private func tickRow(key: String, title: String, detail: String) -> some View {
        let done = store.warmupDone.contains(key)
        return Button {
            if done {
                store.warmupDone.remove(key)
            } else {
                store.warmupDone.insert(key)
            }
        } label: {
            HStack(spacing: Space.m) {
                ZStack {
                    Circle()
                        .fill(done ? Color.accent : Color.clear)
                    Circle()
                        .strokeBorder(done ? Color.accent : Color.track, lineWidth: Sizes.buttonRing)
                    if done {
                        Icon.logSet.image()
                            .resizable()
                            .frame(width: Sizes.icon, height: Sizes.icon)
                            .foregroundStyle(.inkOnFill)
                    }
                }
                .frame(width: Sizes.smallButtonMedallion, height: Sizes.smallButtonMedallion)
                VStack(alignment: .leading, spacing: Space.xxs) {
                    Text(title)
                        .typeStyle(TypeScale.body)
                        .foregroundStyle(.ink)
                    if !detail.isEmpty {
                        Text(detail)
                            .typeStyle(TypeScale.footnote)
                            .foregroundStyle(.inkSoft)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.vertical, Space.s)
            .frame(minHeight: Sizes.touch)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(done ? [.isButton, .isSelected] : .isButton)
    }
}
