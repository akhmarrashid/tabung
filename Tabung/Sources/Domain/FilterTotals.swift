import Foundation

/// What a list of transactions adds up to: how many there are, the money
/// that came in and the money that was spent.
struct FilterTotals: Equatable, Sendable {
    let count: Int
    /// Sum of deposits (`addMoney`).
    let moneyIn: Decimal
    /// Sum of spending (`spend`).
    let spent: Decimal
}

extension MoneyCalculator {

    /// Totals for the transactions shown by a filter in the Transactions
    /// list. Moves between a pot and Unallocated don't change what you have,
    /// so they count in `count` but add nothing to `moneyIn` or `spent`.
    static func filterTotals(_ transactions: [TransactionSnapshot]) -> FilterTotals {
        var moneyIn: Decimal = 0
        var spent: Decimal = 0
        for transaction in transactions {
            switch transaction.kind {
            case .addMoney: moneyIn += transaction.amount
            case .spend: spent += transaction.amount
            case .takeFromPot, .moveToPot: break
            }
        }
        return FilterTotals(count: transactions.count, moneyIn: moneyIn, spent: spent)
    }
}
