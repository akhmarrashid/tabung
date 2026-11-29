import Foundation
import SwiftData

/// Why an edit or deletion was refused, in words the user can read.
struct TransactionEditError: LocalizedError, Equatable {
    let message: String
    var errorDescription: String? { message }
}

/// Edit and delete past transactions without breaking the books.
///
/// Every change is first tried on a value-type copy of the account
/// (`AccountSnapshot`). If `MoneyCalculator` says it would push a pot or
/// Unallocated below zero, the change is refused and nothing is written.
enum TransactionEditing {

    /// Deletes `transaction` (and, via the cascade rule, its allocations).
    static func delete(_ transaction: Transaction, in context: ModelContext) throws {
        if let account = transaction.account {
            let before = account.snapshot
            let after = before.removing(transactionID: transaction.id)
            try check(before: before, after: after, account: account, action: "Deleting this transaction")
        }
        context.delete(transaction)
        try context.save()
    }

    /// Updates `transaction` in place. Its kind and account never change —
    /// to change those, delete it and add a new one.
    ///
    /// - Parameters:
    ///   - pot: the pot for `takeFromPot` / `moveToPot`; ignored otherwise.
    ///   - allocations: the per-pot split for `addMoney`; ignored otherwise.
    static func update(
        _ transaction: Transaction,
        amount: Decimal,
        date: Date,
        note: String,
        pot: Pot?,
        allocations: [(pot: Pot, amount: Decimal)],
        in context: ModelContext
    ) throws {
        guard amount > 0 else {
            throw TransactionEditError(message: "The amount must be more than RM 0.00.")
        }

        let kind = transaction.kind
        let usesPot = kind == .takeFromPot || kind == .moveToPot
        let usesAllocations = kind == .addMoney
        let relatedPot = usesPot ? pot : nil
        let splits = usesAllocations ? allocations.filter { $0.amount > 0 } : []

        if usesPot, relatedPot == nil {
            throw TransactionEditError(message: "Choose a pot.")
        }
        let splitTotal = splits.reduce(Decimal.zero) { $0 + $1.amount }
        if splitTotal > amount {
            throw TransactionEditError(
                message: "The pot split (\(Money.format(splitTotal))) is more than the deposit (\(Money.format(amount)))."
            )
        }

        if let account = transaction.account {
            let edited = TransactionSnapshot(
                id: transaction.id,
                kind: kind,
                amount: amount,
                date: date,
                note: note,
                relatedPotId: relatedPot?.id,
                allocations: splits.map { AllocationItem(potId: $0.pot.id, amount: $0.amount) }
            )
            let before = account.snapshot
            let after = before.replacing(edited)
            try check(before: before, after: after, account: account, action: "This change")
        }

        transaction.amount = amount
        transaction.date = date
        transaction.note = note
        transaction.relatedPot = relatedPot

        for old in transaction.allocations {
            context.delete(old)
        }
        transaction.allocations = []
        for split in splits {
            let allocation = Allocation(amount: split.amount, pot: split.pot)
            allocation.transaction = transaction
            transaction.allocations.append(allocation)
            context.insert(allocation)
        }

        try context.save()
    }

    // MARK: - Validation

    /// Throws if going from `before` to `after` would refill a deleted pot or
    /// push a pot / Unallocated below zero. `action` starts the error message.
    /// Also used by `AccountEditing` for starting-balance changes.
    static func check(
        before: AccountSnapshot,
        after: AccountSnapshot,
        account: Account,
        action: String
    ) throws {
        // A deleted pot must stay at zero, or its money would be hidden.
        let refilled = account.pots.filter { pot in
            pot.isArchived && MoneyCalculator.potBalance(potId: pot.id, transactions: after.transactions) != 0
        }
        if !refilled.isEmpty {
            let names = ListFormatter.localizedString(byJoining: refilled.map(\.name))
            throw TransactionEditError(
                message: "\(action) would change the balance of \(names), which has been deleted."
            )
        }

        let problems = MoneyCalculator.newViolations(from: before, to: after)
        guard !problems.isEmpty else { return }

        let descriptions = problems.map { violation -> String in
            switch violation {
            case let .pot(id, balance):
                let name = account.pots.first { $0.id == id }?.name ?? "a pot"
                return "\(name) at \(Money.format(balance))"
            case let .unallocated(balance):
                return "Unallocated at \(Money.format(balance))"
            }
        }
        throw TransactionEditError(
            message: "\(action) would leave \(ListFormatter.localizedString(byJoining: descriptions))."
        )
    }
}
