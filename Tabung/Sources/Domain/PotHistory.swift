import Foundation

// MARK: - Pot history
//
// How each transaction changed one pot, with the pot's balance after it.
// Used by the pot detail screen.

/// One line of a pot's history.
struct PotHistoryEntry: Equatable, Sendable {
    let transactionId: UUID
    let date: Date
    /// Money into the pot (positive) or out of it (negative).
    let change: Decimal
    /// What the pot held once this and every earlier transaction counted.
    let balanceAfter: Decimal
}

extension MoneyCalculator {

    /// Every transaction that moved money into or out of `potId`, newest
    /// first, with the pot's running balance.
    ///
    /// Balances run oldest to newest by date. Transactions on the same date
    /// keep the order they are given in, so pass them oldest first.
    /// Transactions that leave the pot unchanged are skipped.
    static func potHistory(potId: UUID, transactions: [TransactionSnapshot]) -> [PotHistoryEntry] {
        let ordered = transactions.enumerated().sorted { lhs, rhs in
            lhs.element.date != rhs.element.date
                ? lhs.element.date < rhs.element.date
                : lhs.offset < rhs.offset
        }

        var balance = Decimal.zero
        var entries: [PotHistoryEntry] = []
        for (_, transaction) in ordered {
            let change = potBalance(potId: potId, transactions: [transaction])
            guard change != 0 else { continue }
            balance += change
            entries.append(PotHistoryEntry(
                transactionId: transaction.id,
                date: transaction.date,
                change: change,
                balanceAfter: balance
            ))
        }
        return entries.reversed()
    }
}
