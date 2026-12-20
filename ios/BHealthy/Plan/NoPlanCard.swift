import DesignSystem
import DesignTokens
import SwiftUI

/// The one card before a plan is in, on Today and You: import your own plan,
/// or try the sample.
struct NoPlanCard: View {
    @Environment(PlanStore.self) private var store

    var body: some View {
        VStack(alignment: .leading, spacing: Space.l) {
            VStack(alignment: .leading, spacing: Space.xs) {
                Text("Let's get your plan in")
                    .typeStyle(TypeScale.headline)
                Text("BHealthy trains from your own plan file.")
                    .typeStyle(TypeScale.callout)
                    .foregroundStyle(.inkSoft)
            }
            VStack(spacing: Space.m) {
                Button("Import your plan") {
                    store.isPickingFile = true
                }
                .medallion(.main, .icon(.importPlan))
                Button("Try the sample plan") {
                    Task { await store.checkSample() }
                }
                .medallion(.secondary, .icon(.train))
            }
        }
        .card()
    }
}
