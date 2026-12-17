import Foundation

// MARK: - Pot deadline
//
// What a pot needs saved each month to reach its target by a chosen date.
// Pure value math, like the rest of the Domain layer.

extension MoneyCalculator {

    /// Whole months left until `deadline`, counting a part month as a full
    /// one (at least 1). `nil` when the deadline is today or already past.
    static func monthsUntil(
        _ deadline: Date,
        asOf now: Date,
        calendar: Calendar = .current
    ) -> Int? {
        let start = calendar.startOfDay(for: now)
        let end = calendar.startOfDay(for: deadline)
        guard end > start else { return nil }
        let parts = calendar.dateComponents([.month, .day], from: start, to: end)
        let months = (parts.month ?? 0) + ((parts.day ?? 0) > 0 ? 1 : 0)
        return max(1, months)
    }

    /// Amount to add per month so `remaining` is covered by `deadline`,
    /// rounded up to the sen so the target is really reached. `nil` when
    /// nothing is left to save or the deadline has passed.
    static func requiredMonthly(
        remaining: Decimal,
        deadline: Date,
        asOf now: Date,
        calendar: Calendar = .current
    ) -> Decimal? {
        guard remaining > 0,
              let months = monthsUntil(deadline, asOf: now, calendar: calendar)
        else { return nil }
        return (remaining / Decimal(months)).rounded(scale: 2, mode: .up)
    }

    /// Whole days from `now` to `deadline`. `nil` when the deadline is
    /// today or already past, matching `monthsUntil`.
    static func daysUntil(
        _ deadline: Date,
        asOf now: Date,
        calendar: Calendar = .current
    ) -> Int? {
        let start = calendar.startOfDay(for: now)
        let end = calendar.startOfDay(for: deadline)
        guard end > start else { return nil }
        return calendar.dateComponents([.day], from: start, to: end).day
    }

    /// Days left, only when the deadline is within `withinDays` (default 30),
    /// so the pot row shows a countdown just when it is close.
    static func daysLeftIfSoon(
        _ deadline: Date,
        asOf now: Date,
        withinDays: Int = 30,
        calendar: Calendar = .current
    ) -> Int? {
        guard let days = daysUntil(deadline, asOf: now, calendar: calendar),
              days <= withinDays
        else { return nil }
        return days
    }
}
