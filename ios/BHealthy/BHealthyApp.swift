import DesignSystem
import Persistence
import SwiftUI

@main
struct BHealthyApp: App {
    @State private var plans: PlanStore
    @State private var today: TodayStore
    @State private var backup: BackupStore

    init() {
        FontRegistry.registerFonts()
        // Opening is quick and the tabs need the plan first. If it fails, the
        // app says so rather than training into a database that isn't there.
        let database = try? AppDatabase.openAppFile()
        _plans = State(initialValue: PlanStore(database: database))
        _today = State(initialValue: TodayStore(database: database))
        _backup = State(initialValue: BackupStore(database: database))
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(plans)
                .environment(today)
                .environment(backup)
                .task {
                    await plans.load()
                    await backup.load()
                }
        }
    }
}
