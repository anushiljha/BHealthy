import UIKit

/// The few more seconds iOS gives an app that has just left the screen, to
/// finish what it's doing. End it as soon as that's done: an app that keeps it
/// past the limit is closed.
final class BackgroundTime {
    private var id = UIBackgroundTaskIdentifier.invalid

    init(for work: String) {
        id = UIApplication.shared.beginBackgroundTask(withName: work) { [weak self] in
            self?.end()
        }
    }

    func end() {
        guard id != .invalid else { return }
        UIApplication.shared.endBackgroundTask(id)
        id = .invalid
    }
}
