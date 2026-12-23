import CoreEngine
import DesignSystem
import DesignTokens
import Persistence
import SwiftUI

/// The card you log a set on: which set, the lift, its weight and reps, and one
/// button. Changing a set, a drop and typing a number all happen on it too.
struct LiftCard: View {
    let flow: SessionFlow
    let slot: SessionSlot
    let words: SessionWords
    let openMenu: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize

    private var store: SessionStore { flow.store }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            head
            if !store.draft.drops.isEmpty, store.typing == nil { dropSwitch }
            numbers
                .padding(.top, Space.xs)
            if let entry = store.typing.flatMap({ _ in store.entry }) {
                NumberPad(takesPoint: entry.takesPoint) { store.press($0) }
                    .transition(.opacity)
                Button("Done") { store.commitTyping() }
                    .medallion(.main, .letter(slot.tag), trailing: .logSet)
            } else {
                if store.mode == .changing {
                    extras
                        .padding(.top, Space.s)
                }
                if let problem = store.problem {
                    Text(problem)
                        .typeStyle(TypeScale.footnote)
                        .foregroundStyle(.warn)
                        .fixedSize(horizontal: false, vertical: true)
                }
                mainButton
                    .padding(.top, Space.xs)
                quietButton
            }
        }
    }

    // MARK: The top of the card

    private var head: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: Space.s) {
                Text(words.cardLine(store, slot: slot))
                    .typeStyle(TypeScale.callout)
                    .foregroundStyle(.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, minHeight: Sizes.touch, alignment: .leading)
                if store.typing == nil {
                    if store.mode == .logging {
                        WordButton("Skip", alignment: .trailing) { Task { await flow.skipSet() } }
                            .accessibilityLabel("Skip this set")
                    } else {
                        WordButton("Cancel", alignment: .trailing) { flow.endChange() }
                    }
                }
            }
            Button(action: openMenu) {
                Text(slot.exercise.name)
                    .typeStyle(TypeScale.title)
                    .lineLimit(typeSize.isAccessibilitySize ? 3 : 1)
                    .minimumScaleFactor(0.7)
                    .multilineTextAlignment(.leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .allowsHitTesting(store.typing == nil)
            .accessibilityAddTraits(.isHeader)
            .accessibilityHint("Opens the lift's menu")
        }
    }

    /// Turns the card between the set and its drops.
    private var dropSwitch: some View {
        SegmentedSwitch(
            "Set and drops", selection: store.openDrop.map { $0 + 1 } ?? 0,
            options: Array(0...store.draft.drops.count),
            title: { $0 == 0 ? "Set" : "Drop \($0)" },
            onSelect: { store.turn(to: $0 == 0 ? nil : $0 - 1) }
        )
    }

    // MARK: The numbers

    private var numbers: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: Space.l))
            : AnyLayout(HStackLayout(alignment: .top, spacing: Space.s))
        return layout {
            if store.showsWeight {
                WeightControl(
                    weight: Binding { store.weight } set: { store.weight = $0 },
                    step: store.step(for: slot), drawing: WeightDrawing(slot),
                    caption: { words.weightCaption($0, slot: slot) }, opening: store.opening,
                    typing: store.typing == .weight ? store.entry : nil,
                    edit: { startTyping(.weight) }
                )
                .frame(maxWidth: .infinity)
                .opacity(store.typing == .count ? 0.4 : 1)
            }
            RepsControl(
                count: Binding { store.count } set: { store.count = $0 }, target: slot.live.target,
                caption: words.countCaption(slot, aims: store.openDrop == nil), isAlone: !store.showsWeight,
                typing: store.typing == .count ? store.entry : nil,
                edit: { startTyping(.count) }
            )
            .id(store.opening)
            .frame(maxWidth: .infinity)
            .opacity(store.typing == .weight ? 0.4 : 1)
        }
        .frame(maxWidth: .infinity)
    }

    private func startTyping(_ field: SessionStore.Field) {
        withAnimation(Motion.allowed(Motion.gentle, reduceMotion: reduceMotion)) { store.startTyping(field) }
    }

    // MARK: Changing a set

    /// The reps left and the note, which only a logged set has.
    private var extras: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            HStack {
                RepsLeftPicker(picked: store.rir, words: words) { store.rir = $0 }
                Spacer(minLength: Space.s)
                if slot.exercise.allowsDropSets {
                    WordButton("Add a drop", color: .accentText, alignment: .trailing) { store.addDrop() }
                }
            }
            TextField("Add a note", text: Binding { store.note } set: { store.note = $0 })
                .typeStyle(TypeScale.callout)
                .submitLabel(.done)
                .padding(.horizontal, Space.m)
                .frame(minHeight: Sizes.touch)
                .background(.field, in: RoundedRectangle(cornerRadius: Radius.field, style: .continuous))
        }
    }

    // MARK: The buttons

    private var mainButton: some View {
        let title = switch store.mode {
        case .logging: words.logLabel(set: store.openNumber, drops: store.draft.drops.count)
        case .changing: "Save set"
        case .takingBack: "Log it after all"
        }
        return Button(title) {
            Task {
                if store.mode == .logging { await flow.log() } else { await flow.saveChange() }
            }
        }
        .medallion(.main, .letter(slot.tag), trailing: .logSet)
    }

    @ViewBuilder
    private var quietButton: some View {
        if store.openDrop != nil {
            WordButton("Remove the drop", color: .inkSoft) { store.removeOpenDrop() }
                .frame(maxWidth: .infinity)
        } else if store.mode == .changing {
            if store.canRemoveSet {
                WordButton("Remove set", color: .warn) { Task { await flow.removeSet() } }
                    .frame(maxWidth: .infinity)
            } else {
                Text("It's the only set. To remove it, delete the session.")
                    .typeStyle(TypeScale.footnote)
                    .foregroundStyle(.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, minHeight: Sizes.touch)
            }
        }
    }
}
