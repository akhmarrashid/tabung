import Foundation

/// The usual month: average money in, spent and saved into pots.
struct MonthlyAverages: Equatable, Sendable {
    let moneyIn: Decimal
    let spent: Decimal
    let savedToPots: Decimal
    /// How many past months the averages cover (1 to `maxMonths`).
    let basisMonths: Int
}

extension MoneyCalculator {

    /// Average month over up to `maxMonths` complete calendar months before
    /// the month containing `now`. The window starts no earlier than the
    /// first month with any activity; quiet months inside the window count
    /// as zero. Averages are rounded to sen.
    ///
    /// `nil` when there is no complete month of history yet.
    static func monthlyAverages(
        _ summaries: [MonthSummary],
        asOf now: Date,
        maxMonths: Int = 3,
        calendar: Calendar = .current
    ) -> MonthlyAverages? {
        guard maxMonths > 0,
              let currentStart = calendar.dateInterval(of: .month, for: now)?.start,
              let earliest = summaries.map(\.month).min(),
              let earliestStart = calendar.dateInterval(of: .month, for: earliest)?.start
        else { return nil }

        let available = calendar.dateComponents([.month], from: earliestStart, to: currentStart).month ?? 0
        let basis = min(maxMonths, available)
        guard basis > 0,
              let windowStart = calendar.date(byAdding: .month, value: -basis, to: currentStart)
        else { return nil }

        let window = summaries.filter { $0.month >= windowStart && $0.month < currentStart }
        let count = Decimal(basis)
        func average(_ total: Decimal) -> Decimal {
            (total / count).rounded(scale: 2, mode: .plain)
        }
        return MonthlyAverages(
            moneyIn: average(window.reduce(Decimal.zero) { $0 + $1.moneyIn }),
            spent: average(window.reduce(Decimal.zero) { $0 + $1.spent }),
            savedToPots: average(window.reduce(Decimal.zero) { $0 + $1.savedToPots }),
            basisMonths: basis
        )
    }
}
