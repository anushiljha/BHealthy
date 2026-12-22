import CoreEngine
import DesignSystem
import DesignTokens
import SwiftUI

/// Two optional things Home uses: your name, for the greeting, and a goal
/// weight, for the flag on its body-weight line. Both save as you leave them.
/// Beside the goal, a switch picks pounds or kilograms for body weight.
struct ProfileCard: View {
    private enum Field: Hashable {
        case name, goal
    }

    private struct SavedGoal: Equatable {
        let pounds: Double?
        let unit: BodyWeightUnit
    }

    @Environment(TodayStore.self) private var store
    @State private var name = ""
    /// The goal as typed, and the unit it's typed in. They change together, so
    /// a switch never reads one unit's number as the other's.
    @State private var goal = ""
    @State private var unit = BodyWeightUnit.pounds
    @FocusState private var focus: Field?

    private var savedName: String { store.snapshot?.settings.yourName ?? "" }
    private var savedGoal: SavedGoal {
        let settings = store.snapshot?.settings
        return SavedGoal(pounds: settings?.goalWeight, unit: settings?.bodyWeightUnit ?? .pounds)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            CardTag("For Home")
            field("Your name") {
                TextField("Optional", text: $name)
                    .textContentType(.givenName)
                    .submitLabel(.done)
                    .focused($focus, equals: .name)
                    .onSubmit { focus = nil }
            }
            HStack(alignment: .bottom, spacing: Space.s) {
                field("Goal weight", spoken: "Goal weight in \(unit.spoken)") {
                    TextField("Optional", text: $goal)
                        .keyboardType(.decimalPad)
                        .focused($focus, equals: .goal)
                }
                SegmentedSwitch(
                    "Body weight unit",
                    selection: savedGoal.unit,
                    options: BodyWeightUnit.allCases,
                    title: \.symbol,
                    onSelect: { pickUnit($0) }
                )
                .frame(width: Sizes.unitSwitch)
            }
            Text("Your name joins the greeting, and the goal is a flag on your weight line. Both stay on this phone and in your backups. Kilograms are for body weight only.")
                .typeStyle(TypeScale.footnote)
                .foregroundStyle(.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
        .card()
        .toolbar {
            // The number pad has no return key.
            ToolbarItemGroup(placement: .keyboard) {
                if focus == .goal {
                    Spacer()
                    Button("Done") { focus = nil }
                }
            }
        }
        .onChange(of: savedName, initial: true) { _, saved in name = saved }
        .onChange(of: savedGoal, initial: true) { showSavedGoal() }
        .onChange(of: focus) { left, _ in
            switch left {
            case .name: saveName()
            case .goal: Task { await saveGoal() }
            case nil: break
            }
        }
    }

    private func field(_ title: String, spoken: String? = nil, @ViewBuilder input: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            Text(title)
                .typeStyle(TypeScale.footnote)
                .foregroundStyle(.inkSoft)
                .accessibilityHidden(true)
            input()
                .typeStyle(TypeScale.body)
                .foregroundStyle(.ink)
                .padding(.horizontal, Space.m)
                .frame(minHeight: Sizes.touch)
                .background(.field, in: RoundedRectangle(cornerRadius: Radius.field, style: .continuous))
                .accessibilityLabel(spoken ?? title)
        }
    }

    private func saveName() {
        guard name != savedName else { return }
        let typed = name
        Task {
            await store.setYourName(typed)
            // As saved: trimmed, and cut to the limit.
            name = savedName
        }
    }

    /// Saves a weight the ruler could show, or clears it. Anything else goes
    /// back to what it was.
    private func saveGoal() async {
        let saved = store.snapshot?.settings.goalWeight
        guard goal != text(saved) else { return }
        let typed = goal.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        if typed.isEmpty {
            await store.setGoalWeight(nil)
        } else if let value = Double(typed), unit.range.contains(value) {
            await store.setGoalWeight(unit.pounds(value, keeping: saved))
        }
        showSavedGoal()
    }

    /// A goal still being typed is in the old unit, so it's saved first.
    private func pickUnit(_ picked: BodyWeightUnit) {
        focus = nil
        Task {
            await saveGoal()
            await store.setBodyWeightUnit(picked)
        }
    }

    private func showSavedGoal() {
        unit = savedGoal.unit
        goal = text(savedGoal.pounds)
    }

    private func text(_ pounds: Double?) -> String {
        pounds.map { unit.number($0) } ?? ""
    }
}
