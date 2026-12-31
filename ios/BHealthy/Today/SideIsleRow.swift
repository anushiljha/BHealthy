import DesignSystem
import DesignTokens
import SwiftUI

/// What a small island on Today says: the walk-run's, or the home routine's.
struct IsleGlance {
    let title: String
    let line: String
    let patches: [IsleView.Patch]
    var pose: Mascot.Pose?
}

/// Something to do besides the workout, on its own small island under the button.
struct SideIsleRow: View {
    let glance: IsleGlance
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            HStack(spacing: Space.m) {
                IsleView(patches: glance.patches, width: Sizes.listIsle, cat: glance.pose)
                    // The sleeping cat's Zs.
                    .foregroundStyle(.inkSoft)
                VStack(alignment: .leading, spacing: Space.xxs) {
                    Text(glance.title)
                        .typeStyle(TypeScale.headline)
                        .foregroundStyle(.ink)
                    Text(glance.line)
                        .typeStyle(TypeScale.callout)
                        .foregroundStyle(.inkSoft)
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                Icon.more.image()
                    .resizable()
                    .frame(width: Sizes.icon, height: Sizes.icon)
                    .foregroundStyle(.inkSoft)
                    .accessibilityHidden(true)
            }
            // The cat stands above the island's own frame.
            .padding(.top, Space.m)
        }
        .buttonStyle(JellyButtonStyle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}
