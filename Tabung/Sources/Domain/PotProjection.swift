import Foundation

extension PotPace {

    /// The month a pot should reach its target if it keeps growing at its
    /// recent pace: `monthsToTarget` months after `now`. `nil` when the pot
    /// has no target, isn't growing, or is already there (zero months).
    func projectedFinish(asOf now: Date, calendar: Calendar = .current) -> Date? {
        guard let months = monthsToTarget, months > 0 else { return nil }
        return calendar.date(byAdding: .month, value: months, to: now)
    }
}
