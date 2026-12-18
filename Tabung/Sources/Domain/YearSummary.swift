import Foundation

/// Money in, spent and saved into pots added up over one calendar year.
struct YearSummary: Equatable, Sendable {
    /// The calendar year, e.g. 2026.
    let year: Int
    let moneyIn: Decimal
    let spent: Decimal
    /// Net money put into pots over the year (can be negative).
    let savedToPots: Decimal
    /// How many months in the year had any activity.
    let activeMonths: Int
    /// `moneyIn - spent`.
    var net: Decimal { moneyIn - spent }
}

extension MoneyCalculator {

    /// Totals for the calendar year containing `date`, from the monthly
    /// summaries. `nil` when no month in that year has any activity.
    static func yearSummary(
        _ summaries: [MonthSummary],
        forYearOf date: Date,
        calendar: Calendar = .current
    ) -> YearSummary? {
        let year = calendar.component(.year, from: date)
        let months = summaries.filter { calendar.component(.year, from: $0.month) == year }
        guard !months.isEmpty else { return nil }
        return YearSummary(
            year: year,
            moneyIn: months.reduce(Decimal.zero) { $0 + $1.moneyIn },
            spent: months.reduce(Decimal.zero) { $0 + $1.spent },
            savedToPots: months.reduce(Decimal.zero) { $0 + $1.savedToPots },
            activeMonths: months.count
        )
    }
}
