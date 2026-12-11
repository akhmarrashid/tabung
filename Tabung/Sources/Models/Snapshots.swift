import Foundation
import SwiftData

// MARK: - Model → value-snapshot mapping
//
// The UI reads live SwiftData models, but every balance question is answered
// by the pure `MoneyCalculator`, fed with these snapshots.

extension Account {
    var snapshot: AccountSnapshot {
        AccountSnapshot(
            id: id,
            initialBalance: initialBalance,
            pots: pots.map(\.snapshot),
            transactions: transactions.map(\.snapshot)
        )
    }

    /// Real money in this bank account right now.
    var balance: Decimal { MoneyCalculator.accountBalance(snapshot) }

    /// Money not assigned to any pot yet — the only place spending comes from.
    var unallocated: Decimal { MoneyCalculator.unallocatedBalance(snapshot) }

    /// Sum of money sitting inside this account's pots.
    var totalInPots: Decimal { MoneyCalculator.totalAllocated(snapshot) }

    /// How long Unallocated lasts at the recent pace of spending, if known.
    var runway: Runway? {
        MoneyCalculator.runway(
            unallocated: unallocated,
            summaries: MoneyCalculator.monthlySummaries(transactions.map(\.snapshot)),
            asOf: .now
        )
    }
}

extension Pot {
    var snapshot: PotSnapshot {
        PotSnapshot(id: id, targetAmount: targetAmount, colorHex: colorHex)
    }

    /// Money still needed and how long it will take at the recent pace.
    func pace(asOf now: Date = .now) -> PotPace {
        MoneyCalculator.potPace(
            pot: snapshot,
            transactions: account?.snapshot.transactions ?? [],
            asOf: now
        )
    }

    /// Transactions that moved money into or out of this pot, newest first,
    /// with the pot's balance after each. Same-day transactions are ordered
    /// by when they were recorded.
    var history: [PotHistoryEntry] {
        let transactions = (account?.transactions ?? [])
            .sorted { ($0.date, $0.createdAt) < ($1.date, $1.createdAt) }
            .map(\.snapshot)
        return MoneyCalculator.potHistory(potId: id, transactions: transactions)
    }
}

extension Transaction {
    var snapshot: TransactionSnapshot {
        TransactionSnapshot(
            id: id,
            kind: kind,
            amount: amount,
            date: date,
            note: note,
            relatedPotId: relatedPot?.id,
            allocations: allocations.compactMap { allocation in
                guard let pot = allocation.pot else { return nil }
                return AllocationItem(potId: pot.id, amount: allocation.amount)
            }
        )
    }
}

extension Account {
    /// Problems found in this account's history; empty when it is sound.
    var ledgerIssues: [LedgerIssue] { MoneyCalculator.ledgerIssues(snapshot) }
}
