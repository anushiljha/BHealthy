import CoreEngine
import Foundation
import UserNotifications

/// The run's cues (docs/specs/walk-run.md): a notification for every change still to
/// come, all set at once, so they arrive with the phone locked or the app closed. With
/// the phone locked, a paired watch taps your wrist for each.
enum RunAlerts {
    nonisolated static let prefix = "run-"
    /// iOS keeps this many waiting at most. The longest stage a plan allows has 42.
    private static let most = 64

    /// Sets an alert for each change, in place of any set before.
    static func set(_ changes: [RunClock.Change], rounds: Int) {
        let center = UNUserNotificationCenter.current()
        // Only the ones that aren't about to be replaced: a removal can land after an
        // alert added right behind it under the same name.
        center.removePendingNotificationRequests(withIdentifiers: names(from: changes.count))
        for (place, change) in changes.prefix(most).enumerated() {
            let content = UNMutableNotificationContent()
            content.title = RunWords.alertTitle(change.part)
            content.body = RunWords.alertBody(change.part, rounds: rounds)
            content.sound = UNNotificationSound(named: UNNotificationSoundName(sound(for: change.part)))
            content.threadIdentifier = "run"
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(0.1, change.after), repeats: false)
            center.add(UNNotificationRequest(identifier: name(place), content: content, trigger: trigger)) { _ in }
        }
    }

    static func cancel() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: names(from: 0))
    }

    /// Clears the ones that have arrived, once the app is open and says the same.
    static func clearDelivered() {
        UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: names(from: 0))
    }

    /// Whether alerts were refused, so the run has to say it's silent.
    static func areRefused() async -> Bool {
        await withCheckedContinuation { continuation in
            UNUserNotificationCenter.current().getNotificationSettings { settings in
                continuation.resume(returning: settings.authorizationStatus == .denied)
            }
        }
    }

    private static func name(_ place: Int) -> String { "\(prefix)\(place)" }

    private static func names(from first: Int) -> [String] {
        first < most ? (first..<most).map { name($0) } : []
    }

    private static func sound(for part: RunPart?) -> String {
        switch part?.kind {
        case .jog: "run-jog.wav"
        case .warmup, .walk, .cooldown: "run-walk.wav"
        case nil: "run-done.wav"
        }
    }
}

/// With the app open, a run's alerts only play their notes: the screen already says the
/// rest. The rest alert stays quiet then, as before.
nonisolated final class AlertsWhileOpen: NSObject, UNUserNotificationCenterDelegate, Sendable {
    static let shared = AlertsWhileOpen()

    func userNotificationCenter(
        _ center: UNUserNotificationCenter, willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler(notification.request.identifier.hasPrefix(RunAlerts.prefix) ? [.sound] : [])
    }
}
