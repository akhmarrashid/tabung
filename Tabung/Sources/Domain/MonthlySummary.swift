import Foundation

/// Money in, money out and the net for one calendar month.
struct MonthSummary: Equatable, Sendable {
    /// First instant of the month, in the calendar used to build it.
    let month: Date
    /// Deposits (`addMoney`) in the month.
    let moneyIn: Decimal
    /// Spending (`spend`) in the month.
    let spent: Decimal
    /// `moneyIn - spent`. Negative when more was spent than came in.
    var net: Decimal { moneyIn - spent }
}

extension MoneyCalculator {

    /// One summary per calendar month that has a deposit or a spend, newest
    /// first.
    ///
    /// Moving money between a pot and Unallocated never leaves the account,
    /// so `takeFromPot` / `moveToPot` are ignored. A month with only such
    /// moves has no row.
    static func monthlySummaries(
        _ transactions: [TransactionSnapshot],
        calendar: Calendar = .current
    ) -> [MonthSummary] {
        var totals: [Date: (moneyIn: Decimal, spent: Decimal)] = [:]

        for transaction in transactions {
            guard transaction.kind == .addMoney || transaction.kind == .spend,
                  let month = calendar.dateInterval(of: .month, for: transaction.date)?.start
            else { continue }

            var entry = totals[month] ?? (moneyIn: 0, spent: 0)
            if transaction.kind == .addMoney {
                entry.moneyIn += transaction.amount
            } else {
                entry.spent += transaction.amount
            }
            totals[month] = entry
        }

        return totals
            .map { MonthSummary(month: $0.key, moneyIn: $0.value.moneyIn, spent: $0.value.spent) }
            .sorted { $0.month > $1.month }
    }

    /// How much to pre-fill when topping a pot up towards its target: what
    /// the pot still needs, but never more than is unallocated. Zero when
    /// the pot has no target, is already full, or nothing is unallocated.
    static func topUpAmount(target: Decimal, balance: Decimal, unallocated: Decimal) -> Decimal {
        guard target > 0 else { return 0 }
        return max(min(target - balance, unallocated), 0)
    }
}
