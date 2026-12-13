import Foundation

/// How much of a monthly spending budget a month's spending has used.
struct BudgetUsage: Equatable, Sendable {
    let budget: Decimal
    let spent: Decimal

    /// Budget left; negative when over.
    var remaining: Decimal { budget - spent }
    var isOver: Bool { spent > budget }
    /// Share of the budget used, 0 to 1, for a progress bar (capped at 1).
    var fraction: Double {
        guard budget > 0, spent > 0 else { return 0 }
        let ratio = NSDecimalNumber(decimal: spent / budget).doubleValue
        return min(ratio, 1)
    }
}

extension MoneyCalculator {

    /// Budget usage for `spent`, or `nil` when the budget is zero or less
    /// (meaning no budget is set).
    static func budgetUsage(spent: Decimal, budget: Decimal) -> BudgetUsage? {
        guard budget > 0 else { return nil }
        return BudgetUsage(budget: budget, spent: spent)
    }
}

/// What can still be spent each day to stay inside the monthly budget.
struct DailyAllowance: Equatable, Sendable {
    /// Budget left, divided evenly over the days left, rounded down to the cent.
    let perDay: Decimal
    /// Days left in the month, counting today.
    let daysLeft: Int
}

extension BudgetUsage {

    /// The daily allowance for the rest of the month containing `date`, or
    /// `nil` when `month` is not the current month or no budget is left.
    func dailyAllowance(
        forMonthOf month: Date,
        asOf date: Date,
        calendar: Calendar = .current
    ) -> DailyAllowance? {
        guard remaining > 0,
              calendar.isDate(month, equalTo: date, toGranularity: .month),
              let days = calendar.range(of: .day, in: .month, for: date)?.count
        else { return nil }
        let daysLeft = days - calendar.component(.day, from: date) + 1
        guard daysLeft > 0 else { return nil }
        var share = remaining / Decimal(daysLeft)
        var rounded = Decimal()
        NSDecimalRound(&rounded, &share, 2, .down)
        return DailyAllowance(perDay: rounded, daysLeft: daysLeft)
    }
}
