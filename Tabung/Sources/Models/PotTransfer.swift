import Foundation
import SwiftData

/// Moves money straight from one pot to another.
///
/// It is recorded as two ordinary transactions on the same day — a
/// `takeFromPot` from the source and a `moveToPot` into the destination —
/// so balances stay recomputed from history and nothing new is stored.
/// Both are saved together or not at all.
enum PotTransfer {

    /// The note put on both halves of a transfer when the user adds none.
    static func defaultNote(from source: Pot, to destination: Pot) -> String {
        "Moved \(source.name) → \(destination.name)"
    }

    static func move(
        _ amount: Decimal,
        from source: Pot,
        to destination: Pot,
        note: String = "",
        date: Date = .now,
        in context: ModelContext
    ) throws {
        guard amount > 0 else {
            throw TransactionEditError(message: "The amount must be more than RM 0.00.")
        }
        guard let account = source.account, account.id == destination.account?.id else {
            throw TransactionEditError(message: "Both pots must be in the same account.")
        }
        guard source.id != destination.id else {
            throw TransactionEditError(message: "Choose two different pots.")
        }
        guard !source.isArchived, !destination.isArchived else {
            throw TransactionEditError(message: "A deleted pot can't be used.")
        }
        let available = source.currentAmount
        guard amount <= available else {
            throw TransactionEditError(
                message: "There's only \(Money.format(available)) in \(source.name)."
            )
        }

        let trimmed = note.trimmingCharacters(in: .whitespacesAndNewlines)
        let text = trimmed.isEmpty ? defaultNote(from: source, to: destination) : trimmed

        let out = Transaction(kind: .takeFromPot, amount: amount, note: text, date: date)
        out.account = account
        out.relatedPot = source
        let into = Transaction(kind: .moveToPot, amount: amount, note: text, date: date)
        into.account = account
        into.relatedPot = destination
        context.insert(out)
        context.insert(into)
        try context.save()
    }
}
