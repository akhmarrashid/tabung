import Foundation

/// How long Unallocated money lasts at the usual pace of spending.
struct Runway: Equatable, Sendable {
    /// Average spent per month over the months it was measured on.
    let averageMonthlySpend: Decimal
    /// Unallocated divided by `averageMonthlySpend`, rounded to one decimal.
    let months: Decimal
    /// How many past months the average covers (1 to `maxMonths`).
    let basisMonths: Int
}

extension MoneyCalculator {

    /// Months the `unallocated` balance lasts, using the average monthly
    /// spending over up to `maxMonths` complete calendar months before the
    /// month containing `now`. The window starts no earlier than the first
    /// month with any activity, so a new account isn't averaged against
    /// months that didn't exist; quiet months inside the window count as
    /// zero spending.
    ///
    /// `nil` when there is no complete month of history yet, or nothing was
    /// spent in the window (the balance would last forever).
    static func runway(
        unallocated: Decimal,
        summaries: [MonthSummary],
        asOf now: Date,
        maxMonths: Int = 3,
        calendar: Calendar = .current
    ) -> Runway? {
        guard maxMonths > 0,
              let currentStart = calendar.dateInterval(of: .month, for: now)?.start,
              let earliest = summaries.map(\.month).min(),
              let earliestStart = calendar.dateInterval(of: .month, for: earliest)?.start
        else { return nil }

        // Complete months between the first active month and this one.
        let available = calendar.dateComponents([.month], from: earliestStart, to: currentStart).month ?? 0
        let basis = min(maxMonths, available)
        guard basis > 0,
              let windowStart = calendar.date(byAdding: .month, value: -basis, to: currentStart)
        else { return nil }

        let spent = summaries
            .filter { $0.month >= windowStart && $0.month < currentStart }
            .reduce(Decimal.zero) { $0 + $1.spent }
        guard spent > 0 else { return nil }

        let average = spent / Decimal(basis)
        let months = (max(unallocated, 0) / average).rounded(scale: 1, mode: .down)
        return Runway(averageMonthlySpend: average, months: months, basisMonths: basis)
    }
}
