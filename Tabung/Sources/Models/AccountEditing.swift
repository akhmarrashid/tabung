import Foundation
import SwiftData

/// Edit and delete accounts without breaking the books.
///
/// Name, bank, icon and colour are cosmetic. The starting balance feeds the
/// money math, so a new value is tried on an `AccountSnapshot` copy first and
/// refused if it would push Unallocated below zero (or make it more negative).
enum AccountEditing {

    static func update(
        _ account: Account,
        name: String,
        bankName: String,
        icon: String,
        colorHex: String,
        initialBalance: Decimal,
        in context: ModelContext
    ) throws {
        let trimmedName = name.trimmingCharacters(in: .whitespaces)
        guard !trimmedName.isEmpty else {
            throw TransactionEditError(message: "Give the account a name.")
        }

        if initialBalance != account.initialBalance {
            let before = account.snapshot
            let after = before.withInitialBalance(initialBalance)
            try TransactionEditing.check(
                before: before,
                after: after,
                account: account,
                action: "A starting balance of \(Money.format(initialBalance))"
            )
        }

        account.name = trimmedName
        account.bankName = bankName.trimmingCharacters(in: .whitespaces)
        account.icon = icon
        account.colorHex = colorHex
        account.initialBalance = initialBalance
        try context.save()
    }

    /// Permanently deletes `account` with all its pots and transactions.
    static func delete(_ account: Account, in context: ModelContext) throws {
        context.delete(account)
        try context.save()
    }
}
