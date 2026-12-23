import CoreEngine
import DesignSystem
import DesignTokens
import SwiftUI

/// The lifts that can take another's place, each with what you'd load and what you
/// did last time, so the pick is about what's free and what you know. Tapping one
/// swaps it in, for today unless you keep it.
struct SwapPicker: View {
    let flow: SessionFlow
    let slot: SessionSlot
    let words: SessionWords
    /// The lift picked, and whether to keep it from now on.
    let pick: (SwapChoice, Bool) -> Void

    @State private var keeps = false

    /// Lines the toggle's words up with the lifts' names above it.
    private static let toggleInset = Sizes.loadDrawing - (Sizes.detailButton + Sizes.buttonMedallion) / 2

    private var store: SessionStore { flow.store }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.l) {
                Text("Swap \(slot.exercise.nameInSentence) for")
                    .typeStyle(TypeScale.title)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                VStack(spacing: 0) {
                    ForEach(store.swaps(for: slot)) { choice in
                        row(choice)
                    }
                }
                Button("Keep it from now on") { keeps.toggle() }
                    .medallion(
                        .toggle(isOn: keeps), .icon(.keepSwap), detail: words.keepLine(store.live, isOn: keeps)
                    )
                    .accessibilityAddTraits(keeps ? .isSelected : [])
                    .padding(.leading, Self.toggleInset)
            }
            .foregroundStyle(.ink)
            .padding(Space.inset)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func row(_ choice: SwapChoice) -> some View {
        Button {
            pick(choice, keeps)
        } label: {
            HStack(spacing: Space.m) {
                LoadDrawing(exercise: choice.exercise, loadedWith: choice.loadedWith, size: Sizes.loadDrawing)
                VStack(alignment: .leading, spacing: Space.xxs) {
                    Text(choice.exercise.name)
                        .typeStyle(TypeScale.headline)
                    Text(words.swapLine(choice))
                        .typeStyle(TypeScale.footnote)
                        .foregroundStyle(.inkSoft)
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.vertical, Space.s)
            .hairlineAbove()
        }
        .buttonStyle(JellyButtonStyle())
        .accessibilityElement(children: .combine)
        .accessibilityHint("Swaps it in")
    }
}
