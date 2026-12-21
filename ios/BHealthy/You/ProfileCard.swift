import DesignSystem
import DesignTokens
import SwiftUI

/// Two optional things Home uses: your name, for the greeting, and a goal
/// weight, for the flag on its body-weight line. Both save as you leave them.
struct ProfileCard: View {
    private enum Field: Hashable {
        case name, goal
    }

    @Environment(TodayStore.self) private var store
    @State private var name = ""
    @State private var goal = ""
    @FocusState private var focus: Field?

    private var savedName: String { store.snapshot?.settings.yourName ?? "" }
    private var savedGoal: String { store.snapshot?.settings.goalWeight.map { pounds($0) } ?? "" }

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
            field("Goal weight, lb") {
                TextField("Optional", text: $goal)
                    .keyboardType(.decimalPad)
                    .focused($focus, equals: .goal)
            }
            Text("Your name joins the greeting, and the goal is a flag on your weight line. Both stay on this phone and in your backups.")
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
        .onChange(of: savedGoal, initial: true) { _, saved in goal = saved }
        .onChange(of: focus) { left, _ in
            switch left {
            case .name: saveName()
            case .goal: saveGoal()
            case nil: break
            }
        }
    }

    private func field(_ title: String, @ViewBuilder input: () -> some View) -> some View {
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
                .accessibilityLabel(title)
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
    private func saveGoal() {
        guard goal != savedGoal else { return }
        let typed = goal.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        let value = Double(typed)
        guard typed.isEmpty || value.map(BodyWeightSheet.range.contains) == true else {
            goal = savedGoal
            return
        }
        Task {
            await store.setGoalWeight(value)
            goal = savedGoal
        }
    }
}
