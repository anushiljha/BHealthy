import CoreEngine
import DesignSystem
import DesignTokens
import SwiftUI

/// The lift's name with its cue and notes, then what you can change about it.
/// Only the rows that apply are there.
struct LiftMenu: View {
    let flow: SessionFlow
    let slot: SessionSlot
    let words: SessionWords
    let close: () -> Void

    @State private var isAskingToFinish = false

    private var store: SessionStore { flow.store }

    var body: some View {
        if isAskingToFinish {
            FinishQuestion(
                lifts: store.slots.filter { !$0.live.lift.isFinished }, words: words,
                finish: {
                    close()
                    Task { await flow.finish() }
                },
                keepGoing: close
            )
        } else {
            rows
        }
    }

    private var rows: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.l) {
                VStack(alignment: .leading, spacing: Space.s) {
                    Text(slot.exercise.name)
                        .typeStyle(TypeScale.title)
                        .accessibilityAddTraits(.isHeader)
                    ForEach([slot.planSlot?.cue, slot.exercise.notes].compactMap { $0 }, id: \.self) { line in
                        Text(line)
                            .typeStyle(TypeScale.callout)
                            .foregroundStyle(.inkSoft)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                if let loadedWith = slot.live.loadedWith, slot.exercise.load == .total, loadedWith != .dumbbell {
                    row("Loads with") {
                        SegmentedSwitch(
                            "Loads with", selection: loadedWith, options: [.plates, .pin],
                            title: { $0 == .plates ? "Plates" : "A pin" },
                            onSelect: { load in Task { await store.switchLoad(load) } }
                        )
                    }
                }
                if store.showsWeight {
                    row("Weight step, lb") {
                        SegmentedSwitch(
                            "Weight step", selection: store.step(for: slot), options: SessionStore.stepChoices,
                            title: { pounds($0) },
                            onSelect: { step in Task { await store.setStep(step) } }
                        )
                    }
                }
                VStack(spacing: Space.s) {
                    if slot.exercise.allowsDropSets, store.mode != .changing {
                        Button("Add a drop") {
                            store.addDrop()
                            close()
                        }
                        .medallion(.secondary, .icon(.add))
                    }
                    if !store.showsWeight {
                        Button("Add weight") {
                            store.addWeight()
                            close()
                        }
                        .medallion(.secondary, .icon(.add))
                    }
                    if store.live.loggedSetCount > 0 {
                        Button("Finish workout") { isAskingToFinish = true }
                            .medallion(.secondary, .icon(.logSet))
                    }
                }
            }
            .foregroundStyle(.ink)
            .padding(Space.inset)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .presentationDetents([.medium, .large])
        .presentationBackground(.surface)
    }

    private func row(_ name: String, @ViewBuilder _ control: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: Space.s) {
            Text(name)
                .typeStyle(TypeScale.body)
                .accessibilityHidden(true)
            control()
        }
    }
}
