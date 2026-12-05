import Foundation

/// When the monthly top-up reminder fires. Pure date maths; the actual
/// notification is scheduled by the app.
enum TopUpReminderSchedule {

    /// Days a reminder can be set to. Capped at 28 so it exists every month.
    static let days = 1...28
    static let defaultDay = 1
    /// Hour of the day (24h) the reminder shows.
    static let hour = 9

    static func clampedDay(_ day: Int) -> Int {
        min(max(day, days.lowerBound), days.upperBound)
    }

    /// Repeats every month on `day` at `hour`.
    static func dateComponents(day: Int) -> DateComponents {
        DateComponents(day: clampedDay(day), hour: hour, minute: 0)
    }

    /// The next time the reminder shows, strictly after `date`.
    static func nextDate(after date: Date, day: Int, calendar: Calendar = .current) -> Date? {
        calendar.nextDate(
            after: date,
            matching: dateComponents(day: day),
            matchingPolicy: .nextTime
        )
    }
}
