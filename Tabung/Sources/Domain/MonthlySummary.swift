import Foundation

/// Money in, money out, the net and what was saved into pots for one
/// calendar month.
struct MonthSummary: Equatable, Sendable {
    /// First instant of the month, in the calendar used to build it.
    let month: Date
    /// Deposits (`addMoney`) in the month.
    let moneyIn: Decimal
    /// Spending (`spend`) in the month.
    let spent: Decimal
    /// Net money put into pots in the month: deposit splits and moves into
    /// pots, less moves out of pots. Negative when more came out of pots
    /// than went in.
    let savedToPots: Decimal
    /// `moneyIn - spent`. Negative when more was spent than came in.
    var net: Decimal { moneyIn - spent }
}

extension MoneyCalculator {

    /// One summary per calendar month with any transaction, newest first.
    ///
    /// Moving money between a pot and Unallocated never leaves the account,
    /// so `takeFromPot` / `moveToPot` don't count as money in or spent;
    /// they only change `savedToPots`.
    static func monthlySummaries(
        _ transactions: [TransactionSnapshot],
        calendar: Calendar = .current
    ) -> [MonthSummary] {
        var totals: [Date: (moneyIn: Decimal, spent: Decimal, savedToPots: Decimal)] = [:]

        for transaction in transactions {
            guard let month = calendar.dateInterval(of: .month, for: transaction.date)?.start else { continue }

            var entry = totals[month] ?? (moneyIn: 0, spent: 0, savedToPots: 0)
            switch transaction.kind {
            case .addMoney:
                entry.moneyIn += transaction.amount
            case .spend:
                entry.spent += transaction.amount
            case .moveToPot:
                entry.savedToPots += transaction.amount
            case .takeFromPot:
                entry.savedToPots -= transaction.amount
            }
            entry.savedToPots += transaction.allocations.reduce(Decimal.zero) { $0 + $1.amount }
            totals[month] = entry
        }

        return totals
            .map {
                MonthSummary(
                    month: $0.key,
                    moneyIn: $0.value.moneyIn,
                    spent: $0.value.spent,
                    savedToPots: $0.value.savedToPots
                )
            }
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
