import DesignSystem
import Persistence
import SwiftUI
import UserNotifications

@main
struct BHealthyApp: App {
    @State private var plans: PlanStore
    @State private var updates: PlanUpdateStore
    @State private var today: TodayStore
    @State private var train: TrainStore
    @State private var backup: BackupStore
    @State private var copies: AutomaticBackupStore
    @State private var lockScreen: LockScreen
    @State private var runs: RunStore
    @State private var routines: RoutineStore
    /// Made once per cold start, so the launch never plays between sets.
    @State private var launch = LaunchState()

    init() {
        FontRegistry.registerFonts()
        // Opening is quick and the tabs need the plan first. If it fails, the
        // app says so rather than training into a database that isn't there.
        let database = try? AppDatabase.openAppFile()
        let plans = PlanStore(database: database), today = TodayStore(database: database)
        let backup = BackupStore(database: database)
        _plans = State(initialValue: plans)
        _today = State(initialValue: today)
        _train = State(initialValue: TrainStore(database: database, today: today))
        _updates = State(initialValue: PlanUpdateStore(database: database, plans: plans, today: today))
        _backup = State(initialValue: backup)
        // Here, since the Lock Screen's button can start the app without a screen.
        _lockScreen = State(initialValue: LockScreen(database: database))
        _runs = State(initialValue: RunStore(database: database, today: today))
        _routines = State(initialValue: RoutineStore(database: database, plans: plans, today: today))
        // Before the app has finished opening, or an alert that opens it is missed.
        UNUserNotificationCenter.current().delegate = AlertsWhileOpen.shared
        _copies = State(initialValue: AutomaticBackupStore(database: database, backup: backup, plans: plans, today: today))
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .pickedLook()
                .environment(plans)
                .environment(updates)
                .environment(today)
                .environment(train)
                .environment(backup)
                .environment(copies)
                .environment(lockScreen)
                .environment(runs)
                .environment(routines)
                .environment(launch)
                .task {
                    await plans.load()
                    await backup.load()
                }
        }
    }
}
