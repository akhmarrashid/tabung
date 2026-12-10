import Foundation

// MARK: - Ledger check
//
// A read-only audit of an account's history. Everything in the app writes
// through code that keeps these rules, so a clean account stays clean; the
// check exists to notice damage from an old bug, an interrupted save or a
// bad edit, and to say so instead of showing wrong balances quietly.

enum LedgerIssue: Equatable, Sendable {
    /// A pot or Unallocated is below zero.
    case negativeBalance(BalanceViolation)
    /// A transaction has an amount of zero or less.
    case nonPositiveAmount(transactionID: UUID)
    /// A deposit hands out more to pots than it brought in.
    case allocationsExceedDeposit(transactionID: UUID, deposit: Decimal, allocated: Decimal)
    /// A deposit's allocation is zero or negative.
    case nonPositiveAllocation(transactionID: UUID)
    /// A pot transfer names no pot, or a pot that isn't in the account.
    case unknownPot(transactionID: UUID)
}

extension MoneyCalculator {

    /// Every problem found in `account`; empty when the books are sound.
    static func ledgerIssues(_ account: AccountSnapshot) -> [LedgerIssue] {
        let potIDs = Set(account.pots.map(\.id))
        var issues: [LedgerIssue] = violations(account).map { .negativeBalance($0) }

        for transaction in account.transactions {
            if transaction.amount <= 0 {
                issues.append(.nonPositiveAmount(transactionID: transaction.id))
            }

            switch transaction.kind {
            case .addMoney:
                let allocated = transaction.allocations.reduce(Decimal.zero) { $0 + $1.amount }
                if allocated > transaction.amount {
                    issues.append(.allocationsExceedDeposit(
                        transactionID: transaction.id,
                        deposit: transaction.amount,
                        allocated: allocated
                    ))
                }
                if transaction.allocations.contains(where: { $0.amount <= 0 }) {
                    issues.append(.nonPositiveAllocation(transactionID: transaction.id))
                }
                if transaction.allocations.contains(where: { !potIDs.contains($0.potId) }) {
                    issues.append(.unknownPot(transactionID: transaction.id))
                }
            case .takeFromPot, .moveToPot:
                if let potID = transaction.relatedPotId {
                    if !potIDs.contains(potID) {
                        issues.append(.unknownPot(transactionID: transaction.id))
                    }
                } else {
                    issues.append(.unknownPot(transactionID: transaction.id))
                }
            case .spend:
                break
            }
        }
        return issues
    }
}
