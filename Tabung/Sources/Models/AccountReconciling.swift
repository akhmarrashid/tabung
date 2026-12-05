import Foundation
import SwiftData

/// Brings an account's balance in line with what the bank app shows.
///
/// Balances are never set directly: the difference is added as one
/// ordinary transaction, a deposit to Unallocated when the bank has more or
/// a spend from Unallocated when it has less. A spend bigger than
/// Unallocated is refused, since pots can't go towards spending.
enum AccountReconciling {

    /// The note on the adjusting transaction.
    static let note = "Balance adjustment"

    /// Adds the transaction that makes `account.balance` equal
    /// `bankBalance`, and returns it. Returns `nil` and changes nothing
    /// when they already match.
    @discardableResult
    static func match(
        _ account: Account,
        bankBalance: Decimal,
        date: Date = .now,
        in context: ModelContext
    ) throws -> Transaction? {
        guard let adjustment = MoneyCalculator.balanceAdjustment(from: account.balance, to: bankBalance) else {
            return nil
        }

        if adjustment.kind == .spend, adjustment.amount > account.unallocated {
            throw TransactionEditError(
                message: "Your bank has \(Money.format(adjustment.amount)) less than Tabung, but only \(Money.format(account.unallocated)) is unallocated. Move money out of a pot first, then try again."
            )
        }

        let snapshot = TransactionSnapshot(
            id: UUID(),
            kind: adjustment.kind,
            amount: adjustment.amount,
            date: date,
            note: note,
            relatedPotId: nil,
            allocations: []
        )
        let before = account.snapshot
        try TransactionEditing.check(
            before: before,
            after: before.replacing(snapshot),
            account: account,
            action: "Matching \(Money.format(bankBalance))"
        )

        let transaction = Transaction(kind: adjustment.kind, amount: adjustment.amount, note: note, date: date)
        transaction.account = account
        context.insert(transaction)
        try context.save()
        return transaction
    }
}
