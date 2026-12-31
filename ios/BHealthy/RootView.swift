import DesignSystem
import DesignTokens
import SwiftUI

/// The four tabs, once the database is open.
struct RootView: View {
    private enum TabName: Hashable {
        case home, today, train, you
    }

    @Environment(PlanStore.self) private var store
    @Environment(PlanUpdateStore.self) private var updates
    @Environment(BackupStore.self) private var backup
    @Environment(AutomaticBackupStore.self) private var copies
    @Environment(TodayStore.self) private var today
    @Environment(LockScreen.self) private var lockScreen
    @Environment(RunStore.self) private var runs
    @Environment(RoutineStore.self) private var routines
    @Environment(LaunchState.self) private var launch
    @Environment(\.scenePhase) private var scenePhase
    @State private var tab = TabName.home

    var body: some View {
        // At the root, so Today's Back up now and the You tab share one sheet.
        content
            .shareSheet(for: backup.export?.url) { sent in
                backup.finishExport(sent: sent)
            }
            // Home loads underneath, so the launch never holds it up.
            .overlay {
                if launch.isPlaying {
                    LaunchView()
                        .transition(.opacity)
                }
            }
            .onOpenURL { url in
                guard url == SessionActivity.url else { return }
                // Straight to the set, so nothing plays first.
                launch.finish()
                guard !lockScreen.showNextSet() else { return }
                tab = .today
                lockScreen.isOpeningSession = true
            }
    }

    @ViewBuilder
    private var content: some View {
        switch store.status {
        case .loading:
            Color.page.ignoresSafeArea()
        case .failed(let message):
            VStack(alignment: .leading, spacing: Space.l) {
                Mascot(pose: .umbrella, width: Sizes.mascotSlot)
                Text(message)
                    .typeStyle(TypeScale.body)
            }
            .pageInsets()
            .frame(maxHeight: .infinity)
            .background(.page)
        case .ready:
            TabView(selection: $tab) {
                HomeView(openToday: { tab = .today })
                    .planNotice()
                    .tabItem { tabLabel("Home", .home, for: .home) }
                    .tag(TabName.home)
                TodayView()
                    .planNotice()
                    .tabItem { tabLabel("Today", .today, for: .today) }
                    .tag(TabName.today)
                TrainView()
                    .planNotice()
                    .tabItem { tabLabel("Train", .train, for: .train) }
                    .tag(TabName.train)
                YouView()
                    .planNotice()
                    .tabItem { tabLabel("You", .you, for: .you) }
                    .tag(TabName.you)
            }
            .tint(.ink)
            // Home and Today share one read, again whenever a new plan version
            // arrives, since it can reset settings.
            .task(id: store.stored?.id) { await today.refresh() }
            // A run still going, or one that ended while the app was closed.
            .task { await showRun() }
            .task(id: runs.underWay?.clock) { await runs.waitForEnd() }
            // Never waited for: the app opens on the plan it has.
            .task { await updates.check() }
            .onChange(of: updates.noticeLine) { _, line in
                if let line { AccessibilityNotification.Announcement(line).post() }
            }
            // The log was read, for the first time or after something was saved.
            .onChange(of: today.snapshot) {
                Task { await copies.sendIfDue() }
                // A session settled or replaced since it was last shown.
                Task { await lockScreen.end(besides: today.snapshot?.open?.id) }
            }
            .onChange(of: scenePhase) { _, phase in
                guard phase == .active else { return }
                // A copy that couldn't go last time.
                Task { await copies.sendIfDue() }
                // Back from the background: the day may have turned over.
                Task {
                    await today.refresh()
                    await showRun()
                    await updates.check()
                }
            }
            .fullScreenCover(isPresented: Bindable(runs).isOpen) { RunView() }
            .fullScreenCover(isPresented: Bindable(routines).isOpen) { RoutineView() }
            .planImportFlow()
            .automaticBackupFlow()
        }
    }

    /// Goes back to a run there's something to say about, unless a workout is open.
    private func showRun() async {
        if today.snapshot == nil { await today.refresh() }
        guard today.snapshot?.open == nil, await runs.wake() else { return }
        launch.finish()
        tab = .today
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
