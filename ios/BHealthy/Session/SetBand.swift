import CoreEngine
import DesignSystem
import DesignTokens
import Persistence
import SwiftUI

/// The open set, in place on the braid. While editing: weight × reps, the
/// ruler under whichever is selected, last time and the result so far, and
/// drops where the exercise allows them. Once logged: the numbers, reps left
/// in the tank, and a note.
struct SetBand: View {
    @Bindable var store: SessionStore
    let words: SessionWords
    let position: SetPosition

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var typing: SessionStore.Field?
    @State private var typed = ""
    @FocusState private var typingFocused: Bool
    @State private var isWritingNote = false
    @State private var noteText = ""
    @FocusState private var noteFocused: Bool

    /// The most the weight ruler goes to.
    private static let maxWeight = 1000.0

    var body: some View {
        if let slot = store.slot(position) {
            VStack(alignment: .leading, spacing: Space.m) {
                header(slot)
                switch store.mode {
                case .editing: editing(slot)
                case .logged: logged(slot)
                }
            }
            .padding(.leading, Sizes.bandRail + Space.l)
            .padding(.trailing, Space.inset)
            .padding(.vertical, Space.l)
            .frame(maxWidth: .infinity, alignment: .leading)
            .animation(Motion.allowed(Motion.gentle, reduceMotion: reduceMotion), value: store.mode)
            .onChange(of: typingFocused) { _, focused in
                if !focused { commitTyping(slot) }
            }
            .onChange(of: position) {
                typing = nil
                isWritingNote = false
            }
        }
    }

    // MARK: Header

    private func header(_ slot: SessionSlot) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Space.s) {
            let tag = Text("\(slot.tag) · ").foregroundStyle(.accentText)
            let name = Text(slot.exercise.name).foregroundStyle(.ink)
            Text("\(tag)\(name)")
                .typeStyle(TypeScale.headline)
                .lineLimit(2)
            Spacer(minLength: Space.s)
            Text("SET \(position.set) OF \(slot.live.plannedSets.high)")
                .typeStyle(TypeScale.tag)
                .foregroundStyle(.inkSoft)
                .fixedSize()
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    // MARK: Editing

    @ViewBuilder
    private func editing(_ slot: SessionSlot) -> some View {
        if let cue = slot.planSlot?.cue {
            Text(cue)
                .typeStyle(TypeScale.callout)
                .foregroundStyle(.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
        HStack(alignment: .firstTextBaseline, spacing: Space.s) {
            number(.weight, slot: slot, large: true)
            stepPill(slot)
            Text("×")
                .typeStyle(TypeScale.numberFraction)
                .foregroundStyle(.inkSoft)
                .accessibilityHidden(true)
            number(.count, slot: slot, large: true)
            if slot.live.target.kind != .reps {
                Text(unitLabel(slot.live.target.kind))
                    .typeStyle(TypeScale.body)
                    .foregroundStyle(.inkSoft)
            }
        }
        ruler(slot)
            .id("\(store.field)-\(store.step(for: slot))")
        lastTimeLines(slot)
        if slot.exercise.allowsDropSets {
            drops(slot)
        }
        if store.isLogged(position) {
            Button("Remove this set") {
                Task { await store.removeSelected() }
            }
            .typeStyle(TypeScale.footnote)
            .foregroundStyle(.warn)
            .frame(minHeight: Sizes.touch)
        }
    }

    /// The ± pill over "lb": cycles the weight step for this exercise here.
    private func stepPill(_ slot: SessionSlot) -> some View {
        VStack(spacing: Space.xxs) {
            Button {
                Task { await store.cycleStep() }
            } label: {
                Text("±\(pounds(store.step(for: slot)))")
                    .typeStyle(TypeScale.caption)
                    .foregroundStyle(.ink)
                    .padding(.horizontal, Space.s)
                    .padding(.vertical, Space.xs)
                    .background(.field, in: Capsule())
                    .frame(minWidth: Sizes.touch, minHeight: Sizes.touch)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Weight step, \(pounds(store.step(for: slot))) pounds")
            .accessibilityHint("Changes to the next step")
            Text("lb")
                .typeStyle(TypeScale.footnote)
                .foregroundStyle(.inkSoft)
                .accessibilityHidden(true)
        }
        .alignmentGuide(.firstTextBaseline) { dimensions in dimensions[.lastTextBaseline] }
    }

    @ViewBuilder
    private func ruler(_ slot: SessionSlot) -> some View {
        let last = store.lastTime(position)
        switch store.field {
        case .weight:
            weightRuler(slot, value: $store.draft.weight, notch: last?.weight)
        case .count:
            countRuler(slot, value: countBinding(\.count), notch: last.map { Double($0.count) })
        case .dropWeight(let index):
            if store.draft.drops.indices.contains(index) {
                let lastDrop = last.flatMap { index < $0.drops.count ? $0.drops[index] : nil }
                weightRuler(slot, value: dropBinding(index, weight: true), notch: lastDrop?.weight)
            }
        case .dropCount(let index):
            if store.draft.drops.indices.contains(index) {
                let lastDrop = last.flatMap { index < $0.drops.count ? $0.drops[index] : nil }
                countRuler(slot, value: dropBinding(index, weight: false), notch: lastDrop.map { Double($0.count) })
            }
        }
    }

    private func weightRuler(_ slot: SessionSlot, value: Binding<Double>, notch: Double?) -> some View {
        let step = store.step(for: slot)
        return Ruler(
            value: value,
            in: 0...Self.maxWeight,
            step: step,
            labelEvery: Self.labelEvery(step),
            accessibilityName: "Weight in pounds",
            notch: notch,
            label: { pounds($0) }
        )
    }

    private func countRuler(_ slot: SessionSlot, value: Binding<Double>, notch: Double?) -> some View {
        let target = slot.live.target
        let scale = Self.countScale(target.kind)
        let top = max(target.range.high, target.topFrom)
        return Ruler(
            value: value,
            in: 0...max(scale.max, Double(top * 2)),
            step: scale.step,
            labelEvery: scale.labelEvery,
            accessibilityName: unitLabel(target.kind).capitalized,
            stepWidth: Sizes.rulerStepReps,
            notch: notch,
            zone: Double(target.failsBelow)...Double(top),
            label: { "\(Int($0))" }
        )
    }

    /// Labels every 5 lb for steps of 0.5 or 1 lb, every 10 lb for 2.5 lb
    /// steps, and every 25 lb for 5 lb steps (Buttons in the design tokens).
    static func labelEvery(_ step: Double) -> Int {
        switch step {
        case 0.5: 10
        case 1: 5
        case 2.5: 4
        case 5: 5
        default: max(1, Int((10 / step).rounded()))
        }
    }

    /// The count ruler's step, labels and reach for each kind of target.
    static func countScale(_ kind: TargetKind) -> (step: Double, labelEvery: Int, max: Double) {
        switch kind {
        case .reps: (1, 2, 50)
        case .seconds: (5, 2, 300)
        case .meters: (10, 5, 2000)
        case .steps: (10, 5, 5000)
        }
    }

    private func unitLabel(_ kind: TargetKind) -> String {
        switch kind {
        case .reps: "reps"
        case .seconds: "s"
        case .meters: "m"
        case .steps: "steps"
        }
    }

    @ViewBuilder
    private func lastTimeLines(_ slot: SessionSlot) -> some View {
        VStack(alignment: .leading, spacing: Space.xxs) {
            if let last = store.lastTime(position) {
                Text("Last time \(words.numbers(weight: last.weight, count: last.count, slot: slot))")
                    .typeStyle(TypeScale.footnote)
                    .foregroundStyle(.inkSoft)
            } else if slot.suggestion.reason == .findWorkingWeight && position.set == 1 {
                Text("First time: work up to a weight that fits")
                    .typeStyle(TypeScale.footnote)
                    .foregroundStyle(.inkSoft)
            }
            if let result = store.result(weight: store.draft.weight, count: store.draft.count, at: position) {
                let line = words.resultLine(result, slot: slot)
                Text(line.text)
                    .typeStyle(TypeScale.footnote)
                    .foregroundStyle(line.color)
            }
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func drops(_ slot: SessionSlot) -> some View {
        ForEach(Array(store.draft.drops.enumerated()), id: \.offset) { index, _ in
            HStack(alignment: .firstTextBaseline, spacing: Space.s) {
                Text("↳")
                    .typeStyle(TypeScale.headline)
                    .foregroundStyle(.inkSoft)
                    .accessibilityHidden(true)
                number(.dropWeight(index), slot: slot, large: false)
                Text("×")
                    .typeStyle(TypeScale.headline)
                    .foregroundStyle(.inkSoft)
                    .accessibilityHidden(true)
                number(.dropCount(index), slot: slot, large: false)
                Spacer(minLength: Space.s)
                Button {
                    store.removeDrop(index)
                } label: {
                    Icon.close.image()
                        .resizable()
                        .frame(width: Sizes.icon, height: Sizes.icon)
                        .foregroundStyle(.inkSoft)
                        .frame(width: Sizes.touch, height: Sizes.touch)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Remove drop \(index + 1)")
            }
        }
        Button("Add drop") { store.addDrop() }
            .medallion(.small, .icon(.add))
    }

    // MARK: Numbers

    /// A number to set: tapping selects it for the ruler; tapping it again
    /// once selected opens the keyboard.
    @ViewBuilder
    private func number(_ field: SessionStore.Field, slot: SessionSlot, large: Bool) -> some View {
        let isSelected = store.field == field
        if typing == field {
            TextField("", text: $typed)
                .keyboardType(isWeight(field) ? .decimalPad : .numberPad)
                .focused($typingFocused)
                .typeStyle(large ? TypeScale.numberTyping : TypeScale.headline)
                .foregroundStyle(.ink)
                .multilineTextAlignment(.center)
                .padding(.horizontal, Space.s)
                .background(.fieldTyping, in: RoundedRectangle(cornerRadius: Radius.field, style: .continuous))
                .fixedSize()
                .onAppear { typingFocused = true }
                .onSubmit { commitTyping(slot) }
                .toolbar {
                    ToolbarItemGroup(placement: .keyboard) {
                        Spacer()
                        Button("Done") { typingFocused = false }
                    }
                }
        } else {
            Button {
                if isSelected {
                    typed = text(field)
                    typing = field
                    typingFocused = true
                } else {
                    store.field = field
                }
            } label: {
                VStack(spacing: Space.xxs) {
                    numberText(field, large: large)
                    Capsule()
                        .fill(isSelected ? Color.accent : Color.clear)
                        .frame(height: Sizes.rulerZone)
                }
                .fixedSize()
                .frame(minHeight: Sizes.touch)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(spokenName(field, slot: slot))
            .accessibilityValue(text(field))
            .accessibilityHint(isSelected ? "Type a number instead" : "Selects it for the ruler")
            .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
            .accessibilityAdjustableAction { direction in
                adjust(field, slot: slot, up: direction == .increment)
            }
        }
    }

    /// The weight's whole pounds large and its fraction smaller, as on the mockups.
    @ViewBuilder
    private func numberText(_ field: SessionStore.Field, large: Bool) -> some View {
        let value = text(field)
        if large {
            let parts = value.split(separator: ".", maxSplits: 1)
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                Text(parts.first.map(String.init) ?? value)
                    .typeStyle(TypeScale.number)
                if parts.count > 1 {
                    Text("." + parts[1])
                        .typeStyle(TypeScale.numberFraction)
                }
            }
            .foregroundStyle(.ink)
        } else {
            Text(value)
                .typeStyle(TypeScale.headline)
                .foregroundStyle(.ink)
        }
    }

    private func isWeight(_ field: SessionStore.Field) -> Bool {
        switch field {
        case .weight, .dropWeight: true
        case .count, .dropCount: false
        }
    }

    private func text(_ field: SessionStore.Field) -> String {
        let draft = store.draft
        switch field {
        case .weight: return pounds(draft.weight)
        case .count: return "\(draft.count)"
        case .dropWeight(let index): return draft.drops.indices.contains(index) ? pounds(draft.drops[index].weight) : ""
        case .dropCount(let index): return draft.drops.indices.contains(index) ? "\(draft.drops[index].count)" : ""
        }
    }

    private func spokenName(_ field: SessionStore.Field, slot: SessionSlot) -> String {
        let count = unitLabel(slot.live.target.kind).capitalized
        switch field {
        case .weight: return "Weight in pounds"
        case .count: return count
        case .dropWeight(let index): return "Drop \(index + 1) weight in pounds"
        case .dropCount(let index): return "Drop \(index + 1) \(count.lowercased())"
        }
    }

    /// VoiceOver's swipe up and down: one step at a time, as the ruler moves.
    private func adjust(_ field: SessionStore.Field, slot: SessionSlot, up: Bool) {
        let weightStep = store.step(for: slot) * (up ? 1 : -1)
        let countStep = Int(Self.countScale(slot.live.target.kind).step) * (up ? 1 : -1)
        switch field {
        case .weight:
            store.draft.weight = max(0, store.draft.weight + weightStep)
        case .count:
            store.draft.count = max(0, store.draft.count + countStep)
        case .dropWeight(let index):
            guard store.draft.drops.indices.contains(index) else { return }
            store.draft.drops[index].weight = max(0, store.draft.drops[index].weight + weightStep)
        case .dropCount(let index):
            guard store.draft.drops.indices.contains(index) else { return }
            store.draft.drops[index].count = max(0, store.draft.drops[index].count + countStep)
        }
    }

    /// Takes a typed number, kept to what the ruler allows.
    private func commitTyping(_ slot: SessionSlot) {
        guard let field = typing else { return }
        typing = nil
        let cleaned = typed.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces)
        guard let value = Double(cleaned), value.isFinite, value >= 0 else { return }
        switch field {
        case .weight:
            store.draft.weight = min(value, Self.maxWeight)
        case .count:
            store.draft.count = Int(value.rounded())
        case .dropWeight(let index):
            guard store.draft.drops.indices.contains(index) else { return }
            store.draft.drops[index].weight = min(value, Self.maxWeight)
        case .dropCount(let index):
            guard store.draft.drops.indices.contains(index) else { return }
            store.draft.drops[index].count = Int(value.rounded())
        }
    }

    private func countBinding(_ keyPath: WritableKeyPath<SessionStore.Draft, Int>) -> Binding<Double> {
        Binding(
            get: { Double(store.draft[keyPath: keyPath]) },
            set: { store.draft[keyPath: keyPath] = Int($0.rounded()) }
        )
    }

    private func dropBinding(_ index: Int, weight: Bool) -> Binding<Double> {
        Binding(
            get: {
                guard store.draft.drops.indices.contains(index) else { return 0 }
                let drop = store.draft.drops[index]
                return weight ? drop.weight : Double(drop.count)
            },
            set: { value in
                guard store.draft.drops.indices.contains(index) else { return }
                if weight {
                    store.draft.drops[index].weight = value
                } else {
                    store.draft.drops[index].count = Int(value.rounded())
                }
            }
        )
    }

    // MARK: Logged

    @ViewBuilder
    private func logged(_ slot: SessionSlot) -> some View {
        if let set = store.loggedSet(position) {
            let result = store.result(weight: set.weight, count: set.count, at: position)
            Button {
                store.editNumbers()
            } label: {
                loggedLine(set: set, result: result, slot: slot)
                    .typeStyle(TypeScale.callout)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, minHeight: Sizes.touch, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Change the numbers")
            if !set.drops.isEmpty {
                Text(words.drops(set.drops))
                    .typeStyle(TypeScale.footnote)
                    .foregroundStyle(.inkSoft)
            }
            Text("Reps left in the tank?")
                .typeStyle(TypeScale.callout)
                .foregroundStyle(.inkSoft)
            HStack(spacing: Space.s) {
                ForEach(0...3, id: \.self) { value in
                    rirChip(value, picked: set.rir == value)
                }
            }
            note(set)
        }
    }

    /// "Set 3 logged · 185 × 9 · +1 rep on last time".
    private func loggedLine(set: LiveSet, result: SetResult?, slot: SessionSlot) -> Text {
        let numbers = Text("Set \(position.set) logged · \(words.numbers(weight: set.weight, count: set.count, slot: slot))")
            .foregroundStyle(.ink)
        guard let result else { return numbers }
        let line = words.resultLine(result, slot: slot)
        let separator = Text(" · ").foregroundStyle(.inkSoft)
        let outcome = Text(line.text).foregroundStyle(line.color)
        return Text("\(numbers)\(separator)\(outcome)")
    }

    private func rirChip(_ value: Int, picked: Bool) -> some View {
        Button {
            Task { await store.pickRIR(value) }
        } label: {
            Text(words.rir(value))
                .typeStyle(TypeScale.body)
                .foregroundStyle(picked ? Color.inkOnFill : Color.ink)
                .frame(maxWidth: .infinity, minHeight: Sizes.touch)
                .background(
                    picked ? Color.accent : Color.field,
                    in: RoundedRectangle(cornerRadius: Radius.field, style: .continuous)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(value >= 3 ? "3 or more reps left" : "\(value) reps left")
        .accessibilityAddTraits(picked ? [.isButton, .isSelected] : .isButton)
    }

    @ViewBuilder
    private func note(_ set: LiveSet) -> some View {
        if isWritingNote {
            TextField("A note on this set", text: $noteText)
                .typeStyle(TypeScale.callout)
                .foregroundStyle(.ink)
                .submitLabel(.done)
                .focused($noteFocused)
                .padding(.horizontal, Space.m)
                .frame(minHeight: Sizes.touch)
                .background(.field, in: RoundedRectangle(cornerRadius: Radius.field, style: .continuous))
                .onAppear { noteFocused = true }
                .onSubmit { saveNote() }
                .onChange(of: noteFocused) { _, focused in
                    if !focused { saveNote() }
                }
        } else {
            if let note = set.note {
                Text(note)
                    .typeStyle(TypeScale.callout)
                    .foregroundStyle(.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Button(set.note == nil ? "Add a note" : "Edit the note") {
                noteText = set.note ?? ""
                isWritingNote = true
            }
            .typeStyle(TypeScale.footnote)
            .foregroundStyle(.accentText)
            .frame(minHeight: Sizes.touch)
        }
    }

    private func saveNote() {
        guard isWritingNote else { return }
        isWritingNote = false
        let text = noteText
        Task { await store.saveNote(text) }
    }
}
