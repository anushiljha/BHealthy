import DesignSystem
import DesignTokens
import SwiftUI

/// The one card before a plan is in, on Train and You.
struct NoPlanCard: View {
    var body: some View {
        VStack(alignment: .leading, spacing: Space.l) {
            VStack(alignment: .leading, spacing: Space.xs) {
                Text("Let's get your plan in")
                    .typeStyle(TypeScale.headline)
                Text("BHealthy trains from your own plan file.")
                    .typeStyle(TypeScale.callout)
                    .foregroundStyle(.inkSoft)
            }
            PlanChoices()
        }
        .card()
    }
}

/// The ways to get a plan in: import your own, try the sample, or bring back a log
/// your computer holds.
struct PlanChoices: View {
    @Environment(PlanStore.self) private var store
    @Environment(AutomaticBackupStore.self) private var copies

    var body: some View {
        VStack(spacing: Space.m) {
            Button("Import your plan") {
                store.isPickingFile = true
            }
            .medallion(.main, .icon(.importPlan))
            Button("Try the sample plan") {
                Task { await store.checkSample() }
            }
            .medallion(.secondary, .icon(.train))
            Button("Restore a backup") {
                copies.isSettingUp = true
            }
            .medallion(.secondary, .icon(.restoreBackup))
        }
    }
}
