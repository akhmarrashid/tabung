import Foundation

/// All money math in Tabung lives in this one file.
///
/// It only depends on the value types in `Models.swift`, so this logic can be
/// reused verbatim on Android later (or shared via a Kotlin Multiplatform
/// module) — no UI or persistence code mixed in.
enum MoneyCalculator {

    /// Balance held inside a single pot.
    ///
    /// - Pot grows from: allocations on `addMoney` deposits + `moveToPot` transfers.
    /// - Pot shrinks from: `takeFromPot` transfers back to Unallocated.
    static func potBalance(potId: UUID, transactions: [TransactionSnapshot]) -> Decimal {
        let deposited = transactions
            .flatMap(\.allocations)
            .filter { $0.potId == potId }
            .reduce(Decimal.zero) { $0 + $1.amount }

        let transferredIn = transactions
            .filter { $0.kind == .moveToPot && $0.relatedPotId == potId }
            .reduce(Decimal.zero) { $0 + $1.amount }

        let transferredOut = transactions
            .filter { $0.kind == .takeFromPot && $0.relatedPotId == potId }
            .reduce(Decimal.zero) { $0 + $1.amount }

        return deposited + transferredIn - transferredOut
    }

    /// Sum of money inside all pots of an account.
    static func totalAllocated(_ account: AccountSnapshot) -> Decimal {
        account.pots.reduce(Decimal.zero) { partial, pot in
            partial + potBalance(potId: pot.id, transactions: account.transactions)
        }
    }

    /// Real money in the bank: inflows minus outflows plus the starting balance.
    ///
    /// Moving money between a pot and Unallocated does NOT change this — the
    /// cash never leaves the account.
    static func accountBalance(_ account: AccountSnapshot) -> Decimal {
        let netFlow = account.transactions.reduce(Decimal.zero) { partial, t in
            switch t.kind {
            case .addMoney: return partial + t.amount
            case .spend: return partial - t.amount
            case .takeFromPot, .moveToPot: return partial
            }
        }
        return account.initialBalance + netFlow
    }

    /// Money in the account that is not assigned to any pot yet.
    static func unallocatedBalance(_ account: AccountSnapshot) -> Decimal {
        accountBalance(account) - totalAllocated(account)
    }

    /// Every bucket (pot or Unallocated) whose final balance is below zero.
    static func violations(_ account: AccountSnapshot) -> [BalanceViolation] {
        var result: [BalanceViolation] = account.pots.compactMap { pot in
            let balance = potBalance(potId: pot.id, transactions: account.transactions)
            return balance < 0 ? .pot(id: pot.id, balance: balance) : nil
        }
        let unallocated = unallocatedBalance(account)
        if unallocated < 0 {
            result.append(.unallocated(balance: unallocated))
        }
        return result
    }

    /// Violations a change *causes*: buckets that are below zero in `after`
    /// and were either fine in `before`, or are now even further below zero.
    ///
    /// Comparing against `before` means a bucket that was already negative
    /// doesn't block unrelated edits — only changes that make things worse.
    static func newViolations(from before: AccountSnapshot, to after: AccountSnapshot) -> [BalanceViolation] {
        violations(after).filter { violation in
            switch violation {
            case let .pot(id, balance):
                return balance < potBalance(potId: id, transactions: before.transactions).cappedAtZero
            case let .unallocated(balance):
                return balance < unallocatedBalance(before).cappedAtZero
            }
        }
    }
}

private extension Decimal {
    /// `min(self, 0)`: a non-negative balance counts as "fine", i.e. zero.
    var cappedAtZero: Decimal { self < 0 ? self : 0 }
}
