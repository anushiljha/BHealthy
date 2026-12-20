import Foundation
import UserNotifications

/// The rest alert from the v0.1 spec: when the app leaves the screen during
/// rest, one notification is set for the moment the rest bar turns Go.
/// Logging a set, Skip, or coming back to the app cancels it.
enum RestAlert {
    private static let identifier = "rest-over"

    /// Whether to ask for permission now: only while it's never been asked.
    static func shouldAsk() async -> Bool {
        // The status is read inside the handler, so the settings object never
        // crosses from the notification center's thread.
        await withCheckedContinuation { continuation in
            UNUserNotificationCenter.current().getNotificationSettings { settings in
                continuation.resume(returning: settings.authorizationStatus == .notDetermined)
            }
        }
    }

    static func requestPermission() async {
        _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
    }

    static func schedule(at date: Date, title: String) {
        let interval = date.timeIntervalSinceNow
        guard interval > 0 else { return }
        let content = UNMutableNotificationContent()
        content.title = title
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request) { _ in }
    }

    static func cancel() {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [identifier])
        center.removeDeliveredNotifications(withIdentifiers: [identifier])
    }
}
