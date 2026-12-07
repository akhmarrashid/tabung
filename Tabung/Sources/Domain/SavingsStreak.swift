import Foundation

extension MoneyCalculator {

    /// How many calendar months in a row money has gone into pots (a month
    /// counts when its net `savedToPots` is above zero).
    ///
    /// The streak ends at the current month, or at last month when this
    /// month hasn't had savings yet, so it isn't lost before the month is
    /// over. A month with no activity at all breaks the streak.
    static func savingsStreak(
        _ summaries: [MonthSummary],
        asOf now: Date,
        calendar: Calendar = .current
    ) -> Int {
        guard let thisMonth = calendar.dateInterval(of: .month, for: now)?.start else { return 0 }
        let saved = Set(summaries.filter { $0.savedToPots > 0 }.map(\.month))

        var cursor = thisMonth
        if !saved.contains(cursor) {
            guard let previous = calendar.date(byAdding: .month, value: -1, to: cursor) else { return 0 }
            cursor = previous
        }

        var streak = 0
        while saved.contains(cursor) {
            streak += 1
            guard let previous = calendar.date(byAdding: .month, value: -1, to: cursor) else { break }
            cursor = previous
        }
        return streak
    }
}
