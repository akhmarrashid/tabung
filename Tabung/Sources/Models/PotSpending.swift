import Foundation
import SwiftData

/// Spends money that was saved in a pot, e.g. paying for the car service
/// out of Car.
///
/// Spending always comes out of Unallocated, so this records two ordinary
/// transactions on the same day: a `takeFromPot` that moves the money out of
/// the pot, then a `spend` of the same amount. Unallocated ends where it
/// started. Both are saved together or not at all.
enum PotSpending {

    /// The note put on both halves when the user adds none.
    static func defaultNote(for pot: Pot) -> String {
        "Spent from \(pot.name)"
    }

    static func spend(
        _ amount: Decimal,
        from pot: Pot,
        note: String = "",
        date: Date = .now,
        in context: ModelContext
    ) throws {
        guard amount > 0 else {
            throw TransactionEditError(message: "The amount must be more than RM 0.00.")
        }
        guard let account = pot.account else {
            throw TransactionEditError(message: "This pot isn't in an account.")
        }
        guard !pot.isArchived else {
            throw TransactionEditError(message: "A deleted pot can't be used.")
        }
        let available = pot.currentAmount
        guard amount <= available else {
            throw TransactionEditError(
                message: "There's only \(Money.format(available)) in \(pot.name)."
            )
        }

        let trimmed = note.trimmingCharacters(in: .whitespacesAndNewlines)
        let text = trimmed.isEmpty ? defaultNote(for: pot) : trimmed

        let out = Transaction(kind: .takeFromPot, amount: amount, note: text, date: date)
        out.account = account
        out.relatedPot = pot
        let spent = Transaction(kind: .spend, amount: amount, note: text, date: date)
        spent.account = account
        context.insert(out)
        context.insert(spent)
        try context.save()
    }
}
