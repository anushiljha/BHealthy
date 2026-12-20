import DesignSystem
import DesignTokens
import SwiftUI

/// The three tabs, once the database is open.
struct RootView: View {
    private enum TabName: Hashable {
        case today, train, you
    }

    @Environment(PlanStore.self) private var store
    @Environment(BackupStore.self) private var backup
    @State private var tab = TabName.today

    var body: some View {
        // At the root, so Today's Back up now and the You tab share one sheet.
        content
            .shareSheet(for: backup.export?.url) { sent in
                backup.finishExport(sent: sent)
            }
    }

    @ViewBuilder
    private var content: some View {
        switch store.status {
        case .loading:
            Color.page.ignoresSafeArea()
        case .failed(let message):
            VStack(alignment: .leading, spacing: Space.l) {
                MascotSlot()
                Text(message)
                    .typeStyle(TypeScale.body)
            }
            .pageInsets()
            .frame(maxHeight: .infinity)
            .background(.page)
        case .ready:
            TabView(selection: $tab) {
                TodayView()
                    .tabItem { tabLabel("Today", .today, for: .today) }
                    .tag(TabName.today)
                TrainView()
                    .tabItem { tabLabel("Train", .train, for: .train) }
                    .tag(TabName.train)
                YouView()
                    .tabItem { tabLabel("You", .you, for: .you) }
                    .tag(TabName.you)
            }
            .tint(.ink)
            .planImportFlow()
        }
    }

    /// The selected tab's icon is filled.
    private func tabLabel(_ title: String, _ icon: Icon, for tab: TabName) -> some View {
        Label {
            Text(title)
        } icon: {
            icon.image(self.tab == tab ? .fill : .regular, drawnAt: Sizes.tabIcon)
        }
    }
}
