import Foundation
import SwiftData

/// Deletes pots without rewriting history.
///
/// - Any money left in the pot goes back to Unallocated through an ordinary
///   `takeFromPot` transaction, so the move shows up in history.
/// - A pot that past transactions mention is archived rather than removed,
///   so those transactions keep their pot name and allocations.
/// - A pot with no history at all is removed outright.
enum PotDeletion {

    /// The note on the transaction that empties a pot as it's deleted.
    static func closingNote(for pot: Pot) -> String {
        "Closed pot: \(pot.name)"
    }

    static func delete(_ pot: Pot, in context: ModelContext, date: Date = .now) throws {
        guard let account = pot.account else {
            context.delete(pot)
            try context.save()
            return
        }

        let balance = pot.currentAmount
        if balance < 0 {
            throw TransactionEditError(
                message: "\(pot.name) is at \(Money.format(balance)). Fix its history before deleting it."
            )
        }

        guard hasHistory(pot, in: account) else {
            context.delete(pot)
            try context.save()
            return
        }

        if balance > 0 {
            let closing = Transaction(kind: .takeFromPot, amount: balance, note: closingNote(for: pot), date: date)
            closing.account = account
            closing.relatedPot = pot
            context.insert(closing)
        }
        pot.isArchived = true
        try context.save()
    }

    private static func hasHistory(_ pot: Pot, in account: Account) -> Bool {
        !pot.allocations.isEmpty || account.transactions.contains { $0.relatedPot?.id == pot.id }
    }
}
