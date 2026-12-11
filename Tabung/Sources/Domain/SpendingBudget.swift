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
