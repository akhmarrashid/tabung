import Foundation
import UserNotifications

/// The optional monthly "top up your pots" notification, scheduled on this
/// device only. Toggled in Settings; the day lives in `@AppStorage`.
enum TopUpReminder {
    static let enabledKey = "topUpReminderEnabled"
    static let dayKey = "topUpReminderDay"

    private static let identifier = "tabung.monthly-top-up"

    /// Asks for permission if needed and schedules the reminder.
    /// Returns `false` when notifications are not allowed.
    static func enable(day: Int) async -> Bool {
        let center = UNUserNotificationCenter.current()
        guard (try? await center.requestAuthorization(options: [.alert, .sound])) == true else {
            return false
        }
        await schedule(day: day)
        return true
    }

    /// Replaces any pending reminder with one on `day`.
    static func schedule(day: Int) async {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [identifier])

        let content = UNMutableNotificationContent()
        content.title = "Top up your pots"
        content.body = "A new month: set some money aside for your savings goals."
        content.sound = .default

        let trigger = UNCalendarNotificationTrigger(
            dateMatching: TopUpReminderSchedule.dateComponents(day: day),
            repeats: true
        )
        try? await center.add(UNNotificationRequest(identifier: identifier, content: content, trigger: trigger))
    }

    static func disable() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [identifier])
    }
}
