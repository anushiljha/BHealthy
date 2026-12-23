import SwiftUI

/// A throwaway app for issue #54. It answers whether files in a folder picked
/// outside an app are still there after that app is deleted, and how long the
/// saved access to the folder lasts. It is never merged.
@main
struct FolderCheckApp: App {
    @State private var probe = Probe()

    var body: some Scene {
        WindowGroup {
            CheckView(probe: probe)
                .task { probe.openWithSavedAccess() }
        }
    }
}
