import DesignSystem
import Persistence
import SwiftUI

@main
struct BHealthyApp: App {
    @State private var plans: PlanStore

    init() {
        FontRegistry.registerFonts()
        // Opening is quick and the tabs need the plan first. If it fails, the
        // app says so rather than training into a database that isn't there.
        _plans = State(initialValue: PlanStore(database: try? AppDatabase.openAppFile()))
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(plans)
                .task { await plans.load() }
        }
    }
}
