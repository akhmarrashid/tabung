import Foundation

/// How a month's spending compares with the month before it.
struct SpendingChange: Equatable, Sendable {
    /// Spending in the month before.
    let previousSpent: Decimal
    /// This month's spending less the previous month's. Negative when
    /// spending fell.
    let difference: Decimal
    /// `difference` as a whole percent of `previousSpent`, rounded.
    /// `nil` when the previous month had nothing spent.
    let percent: Int?
}

extension MoneyCalculator {

    /// Compares the calendar month containing `month` with the calendar month
    /// right before it. `nil` when there is no summary for either month, so a
    /// gap in activity never compares against an older month.
    static func spendingChange(
        in summaries: [MonthSummary],
        forMonthOf month: Date,
        calendar: Calendar = .current
    ) -> SpendingChange? {
        guard let thisStart = calendar.dateInterval(of: .month, for: month)?.start,
              let previousStart = calendar.date(byAdding: .month, value: -1, to: thisStart),
              let current = summaries.first(where: { calendar.isDate($0.month, equalTo: thisStart, toGranularity: .month) }),
              let previous = summaries.first(where: { calendar.isDate($0.month, equalTo: previousStart, toGranularity: .month) })
        else { return nil }

        let difference = current.spent - previous.spent
        var percent: Int?
        if previous.spent > 0 {
            let ratio = (difference / previous.spent * 100).rounded(scale: 0, mode: .plain)
            percent = NSDecimalNumber(decimal: ratio).intValue
        }
        return SpendingChange(previousSpent: previous.spent, difference: difference, percent: percent)
    }
}
