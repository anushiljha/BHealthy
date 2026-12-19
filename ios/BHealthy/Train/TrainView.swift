import DesignSystem
import DesignTokens
import SwiftUI

/// Every exercise and every session. Before a plan there's nothing to list.
struct TrainView: View {
    @Environment(PlanStore.self) private var store

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.xl) {
                Text("Train")
                    .typeStyle(TypeScale.title)
                    .accessibilityAddTraits(.isHeader)
                EmptyStateArt(icon: .train)
                Text(store.hasPlan
                     ? "Your exercises and sessions show up here as you train."
                     : "Your exercises show up here once a plan is in.")
                    .typeStyle(TypeScale.body)
                    .foregroundStyle(.inkSoft)
            }
            .pageInsets()
        }
        .background(.page)
    }
}
