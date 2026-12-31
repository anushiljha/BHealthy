import DesignSystem
import DesignTokens
import SwiftUI

/// The walk-run on Today: its own small island, under the workout's button.
struct RunRow: View {
    let run: RunGlance
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            HStack(spacing: Space.m) {
                IsleView(patches: run.patches, width: Sizes.listIsle, cat: run.pose)
                    // The sleeping cat's Zs.
                    .foregroundStyle(.inkSoft)
                VStack(alignment: .leading, spacing: Space.xxs) {
                    Text(run.title)
                        .typeStyle(TypeScale.headline)
                        .foregroundStyle(.ink)
                    Text(run.line)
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
