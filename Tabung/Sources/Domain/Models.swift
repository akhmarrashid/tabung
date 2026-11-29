import Foundation

// MARK: - Transaction kinds
//
// `addMoney`   — external money coming in; split across pots, remainder = Unallocated.
// `spend`      — money going out; always comes from Unallocated.
// `takeFromPot`— deliberately moving money from a pot back to Unallocated.
// `moveToPot`  — deliberately moving Unallocated money into a pot.
enum TransactionKind: String, Codable, CaseIterable, Sendable {
    case addMoney
    case spend
    case takeFromPot
    case moveToPot
}

// MARK: - Value snapshots
//
// These are the only types the money math touches. They carry no SwiftData /
// SwiftUI dependencies, so the same rules can be ported to Android later
// without touching a line of UI code.

struct AccountSnapshot: Sendable {
    let id: UUID
    let initialBalance: Decimal
    let pots: [PotSnapshot]
    let transactions: [TransactionSnapshot]
}

struct PotSnapshot: Sendable {
    let id: UUID
    let targetAmount: Decimal
    let colorHex: String
}

struct TransactionSnapshot: Sendable {
    let id: UUID
    let kind: TransactionKind
    let amount: Decimal
    let date: Date
    let note: String
    /// Pot involved in a takeFromPot / moveToPot transaction.
    let relatedPotId: UUID?
    let allocations: [AllocationItem]
}

struct AllocationItem: Sendable {
    let potId: UUID
    let amount: Decimal
}

// MARK: - Balance violations
//
// A bucket (a pot, or Unallocated) that has gone below zero. Used to refuse
// edits / deletions of past transactions that would break the books.
enum BalanceViolation: Equatable, Sendable {
    case pot(id: UUID, balance: Decimal)
    case unallocated(balance: Decimal)
}

// MARK: - "What if" copies of an account

extension AccountSnapshot {
    /// The same account as if the given transaction had never happened.
    func removing(transactionID: UUID) -> AccountSnapshot {
        AccountSnapshot(
            id: id,
            initialBalance: initialBalance,
            pots: pots,
            transactions: transactions.filter { $0.id != transactionID }
        )
    }

    /// The same account as if it had started with `initialBalance`.
    func withInitialBalance(_ initialBalance: Decimal) -> AccountSnapshot {
        AccountSnapshot(
            id: id,
            initialBalance: initialBalance,
            pots: pots,
            transactions: transactions
        )
    }

    /// The same account with the transaction of the same `id` swapped for
    /// `transaction`. If no transaction has that id, it is appended instead.
    func replacing(_ transaction: TransactionSnapshot) -> AccountSnapshot {
        var updated = transactions
        if let index = updated.firstIndex(where: { $0.id == transaction.id }) {
            updated[index] = transaction
        } else {
            updated.append(transaction)
        }
        return AccountSnapshot(
            id: id,
            initialBalance: initialBalance,
            pots: pots,
            transactions: updated
        )
    }
}
