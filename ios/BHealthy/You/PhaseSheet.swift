import CoreEngine
import DesignSystem
import DesignTokens
import SwiftUI

/// The plan's phases, the one you're in marked. Moving to another takes a
/// hold, since it changes which workouts Today offers from then on.
struct PhaseSheet: View {
    @Environment(\.dismiss) private var dismiss
    let program: Program
    let current: Phase
    let pick: (Phase) -> Void
    @State private var chosenID: String?

    private var chosen: Phase? {
        chosenID.flatMap { program.phase($0) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.xl) {
                VStack(alignment: .leading, spacing: Space.xs) {
                    CardTag("Phase")
                    Text("Which phase are you in?")
                        .typeStyle(TypeScale.title)
                }

                VStack(spacing: Space.s) {
                    ForEach(program.phases, id: \.id) { phase in
                        row(phase)
                    }
                }

                if let chosen {
                    VStack(alignment: .leading, spacing: Space.m) {
                        HoldButton("Hold to move to \(chosen.name)", kind: .main(.icon(.next))) {
                            pick(chosen)
                        }
                        Text("Everything you've logged stays. A phase you haven't trained yet starts at its first workout.")
                            .typeStyle(TypeScale.footnote)
                            .foregroundStyle(.inkSoft)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Button("Close") {
                    dismiss()
                }
                .medallion(.secondary, .icon(.close))
            }
            .pageInsets()
        }
        .background(.page)
        .presentationDetents([.medium, .large])
    }

    /// A phase's name and rotation; the one you're in can't be picked again.
    private func row(_ phase: Phase) -> some View {
        let isCurrent = phase.id == current.id
        let isChosen = phase.id == chosenID
        return Button {
            chosenID = isCurrent ? nil : phase.id
        } label: {
            HStack(spacing: Space.m) {
                VStack(alignment: .leading, spacing: Space.xxs) {
                    Text(phase.name)
                        .typeStyle(TypeScale.body)
                        .foregroundStyle(.ink)
                    Text(isCurrent ? "You're here" : counted(phase.rotation.count, "workout", "workouts") + " in rotation")
                        .typeStyle(TypeScale.footnote)
                        .foregroundStyle(isCurrent ? Color.accentText : Color.inkSoft)
                }
                Spacer(minLength: Space.s)
                if isCurrent || isChosen {
                    Icon.logSet.image()
                        .resizable()
                        .frame(width: Sizes.icon, height: Sizes.icon)
                        .foregroundStyle(.accentText)
                }
            }
            .padding(Space.l)
            .frame(maxWidth: .infinity, minHeight: Sizes.touch, alignment: .leading)
            .background(
                isChosen ? Color.accentSoft : Color.surface,
                in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isCurrent || isChosen ? .isSelected : [])
    }
}
