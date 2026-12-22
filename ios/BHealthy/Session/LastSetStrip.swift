import CoreEngine
import DesignSystem
import DesignTokens
import Persistence
import SwiftUI

/// The set logged last, over the card: its numbers, how it went when there's
/// something to say, and the reps left. Tapping it opens the set to change it.
struct LastSetStrip: View {
    let set: LiveSet
    let slot: SessionSlot
    let result: SetResult?
    let words: SessionWords
    let open: () -> Void
    let setRIR: (Int?) -> Void

    /// Brings the choices back after a pick.
    @State private var isPicking = false
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
            : AnyLayout(HStackLayout(spacing: Space.s))
        layout {
            Button(action: open) {
                VStack(alignment: .leading, spacing: Space.xxs) {
                    numbers
                    // A long name is cut short, never what's left of it.
                    HStack(spacing: 0) {
                        Text(slot.exercise.name)
                        Text(", \(words.progress(slot))")
                            .fixedSize()
                    }
                    .typeStyle(TypeScale.footnote)
                    .foregroundStyle(.inkSoft)
                    .lineLimit(1)
                }
                .frame(maxWidth: .infinity, minHeight: Sizes.touch, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(words.spokenStrip(set, slot: slot, result: result))
            .accessibilityHint("Changes this set")
            repsLeft
                .layoutPriority(1)
        }
        .padding(.leading, Space.inset)
        .padding(.trailing, Space.m)
        .padding(.top, Space.s)
        // The card rounds up over its foot.
        .padding(.bottom, Radius.sheet + Space.xs)
        .fixedSize(horizontal: false, vertical: true)
        .background { SheetTop().fill(.strip) }
    }

    private var numbers: some View {
        HStack(alignment: .firstTextBaseline, spacing: Space.s) {
            Text(words.set(set, slot: slot))
                .typeStyle(TypeScale.headline)
                .foregroundStyle(.ink)
                .minimumScaleFactor(0.7)
            if let outcome = result.flatMap({ words.outcome($0, slot: slot) }) {
                Text(outcome.text)
                    .typeStyle(TypeScale.footnote.weighted(.heavy))
                    .foregroundStyle(outcome.color)
                    .fixedSize()
            }
        }
        .lineLimit(1)
    }

    @ViewBuilder
    private var repsLeft: some View {
        if let rir = set.rir, !isPicking {
            WordButton("\(words.rir(rir)) left") { isPicking = true }
                .accessibilityLabel("\(words.rir(rir)) reps left")
                .accessibilityHint("Shows the choices")
        } else {
            RepsLeftPicker(picked: set.rir, words: words) { value in
                isPicking = false
                setRIR(value)
            }
        }
    }
}

/// Reps left in the tank, from none to 3 or more. Picking the same again clears it.
struct RepsLeftPicker: View {
    let picked: Int?
    let words: SessionWords
    let pick: (Int?) -> Void

    var body: some View {
        VStack(spacing: 0) {
            Text("Reps left?")
                .typeStyle(TypeScale.caption)
                .foregroundStyle(.inkSoft)
                .accessibilityHidden(true)
            HStack(spacing: 0) {
                ForEach(0..<4) { value in
                    let isPicked = picked == value
                    Button {
                        pick(isPicked ? nil : value)
                    } label: {
                        Text(words.rir(value))
                            .typeStyle(TypeScale.body)
                            .foregroundStyle(isPicked ? .inkOnFill : .ink)
                            .frame(width: Space.xxl, height: Space.xxl)
                            .background(isPicked ? Color.accent : Color.clear, in: Circle())
                            .frame(minWidth: Sizes.touch, minHeight: Sizes.touch)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(words.rir(value)) reps left")
                    .accessibilityAddTraits(isPicked ? .isSelected : [])
                }
            }
        }
    }
}
