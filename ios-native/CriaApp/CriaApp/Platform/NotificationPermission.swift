import CriaKit
import UserNotifications

/// The system's notification permission. Cria asks when the user adds a reminder, turns notifications on in Settings
/// or taps the banner about waiting reminders, never on its own because a sync brought a reminder in: the system shows
/// its prompt once, and out of context it is easy to refuse for good.
enum NotificationPermission {
    static func status() async -> UNAuthorizationStatus {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }

    /// Shows the system prompt if it has not been answered yet, and returns whether notifications may be delivered.
    @discardableResult
    static func ask() async -> Bool {
        let center = UNUserNotificationCenter.current()
        let granted = (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        // Reminders, summaries and the badge all wait for permission: let them recount now it is known.
        if granted { NotificationCenter.default.post(name: .criaRefreshSchedules, object: nil) }
        return granted
    }

    /// For the moment a reminder is added. Does nothing once the user has answered, or when notifications are switched
    /// off in Cria.
    static func askForReminder() async {
        guard PreferencesStore().load().notificationsEnabled, await status() == .notDetermined else { return }
        await ask()
    }
}
