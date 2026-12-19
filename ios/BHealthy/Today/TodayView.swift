import DesignSystem
import DesignTokens
import SwiftUI

/// The first tab. Before a plan, it says how to get one in; the workout card
/// arrives with the Today step.
struct TodayView: View {
    @Environment(PlanStore.self) private var store

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.xl) {
                VStack(alignment: .leading, spacing: Space.xxs) {
                    Text(Date.now.formatted(.dateTime.weekday(.wide).month(.wide).day()))
                        .typeStyle(TypeScale.footnote)
                        .foregroundStyle(.inkSoft)
                    Text("Today")
                        .typeStyle(TypeScale.title)
                        .accessibilityAddTraits(.isHeader)
                }
                if let plan = store.stored {
                    VStack(alignment: .leading, spacing: Space.xs) {
                        CardTag("Your plan")
                        Text(plan.name)
                            .typeStyle(TypeScale.headline)
                        Text("It's in. Your next workout shows here once Today is built.")
                            .typeStyle(TypeScale.callout)
                            .foregroundStyle(.inkSoft)
                    }
                    .card()
                } else {
                    EmptyStateArt(icon: .importPlan)
                    NoPlanCard()
                }
            }
            .pageInsets()
        }
        .background(.page)
    }
}
