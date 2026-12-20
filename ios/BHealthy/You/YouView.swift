import DesignSystem
import DesignTokens
import SwiftUI

/// The plan and the app. Backup joins it in a later step.
struct YouView: View {
    @Environment(PlanStore.self) private var store

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.xl) {
                    Text("You")
                        .typeStyle(TypeScale.title)
                        .accessibilityAddTraits(.isHeader)
                    if let plan = store.stored {
                        planCard(plan.name, imported: plan.importedAt)
                    } else {
                        NoPlanCard()
                    }
                    aboutCard
                }
                .pageInsets()
            }
            .background(.page)
            .toolbarVisibility(.hidden, for: .navigationBar)
        }
    }

    private func planCard(_ name: String, imported: Date) -> some View {
        VStack(alignment: .leading, spacing: Space.l) {
            VStack(alignment: .leading, spacing: Space.xs) {
                CardTag("Plan")
                Text(name)
                    .typeStyle(TypeScale.headline)
                Text("Imported \(imported.formatted(.dateTime.month(.wide).day().year()))")
                    .typeStyle(TypeScale.callout)
                    .foregroundStyle(.inkSoft)
            }
            Button("Import a new version") {
                store.isPickingFile = true
            }
            .medallion(.secondary, .icon(.importPlan))
        }
        .card()
    }

    private var aboutCard: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            CardTag("About")
            Text("BHealthy \(Self.version)")
                .typeStyle(TypeScale.body)
            #if DEBUG
            NavigationLink {
                DesignGalleryView()
            } label: {
                debugLink("Design system", icon: .about)
            }
            NavigationLink {
                TodayStatesGallery()
            } label: {
                debugLink("Today's states", icon: .today)
            }
            #endif
        }
        .card()
    }

    /// A row in About that opens a page for checking the design on the phone.
    private func debugLink(_ title: String, icon: Icon) -> some View {
        HStack(spacing: Space.s) {
            icon.image()
                .resizable()
                .frame(width: Sizes.icon, height: Sizes.icon)
            Text(title)
                .typeStyle(TypeScale.body)
        }
        .frame(minHeight: Sizes.touch)
        .foregroundStyle(.accentText)
    }

    /// "0.1 (1)", from the app's own Info.plist.
    private static var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return "\(short) (\(build))"
    }
}
