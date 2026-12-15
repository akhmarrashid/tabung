import Foundation
import SwiftData

/// Moves Unallocated money into every pot that has a target date, giving
/// each its monthly need (see `MoneyCalculator.deadlineSplit`).
///
/// Each pot gets an ordinary `moveToPot` transaction, so balances stay
/// recomputed from history. All are saved together or not at all.
enum PotFunding {

    static let note = "Funded on-track pots"

    /// What each pot with a deadline would get from the account's current
    /// Unallocated money, in list order.
    static func plan(for account: Account, asOf now: Date = .now) -> [(pot: Pot, amount: Decimal)] {
        let active = account.activePots
        let needs = active.compactMap { pot -> AllocationItem? in
            guard let monthly = pot.requiredMonthly(asOf: now) else { return nil }
            return AllocationItem(potId: pot.id, amount: monthly)
        }
        let split = MoneyCalculator.deadlineSplit(needs: needs, for: max(account.unallocated, 0))
        return split.compactMap { item in
            guard let pot = active.first(where: { $0.id == item.potId }) else { return nil }
            return (pot, item.amount)
        }
    }

    /// Carries out `plan(for:)`. Returns the total moved.
    @discardableResult
    static func fund(
        _ account: Account,
        date: Date = .now,
        in context: ModelContext
    ) throws -> Decimal {
        let items = plan(for: account, asOf: date)
        guard !items.isEmpty else {
            throw TransactionEditError(
                message: "No pot with a target date needs money, or there's nothing unallocated."
            )
        }
        for item in items {
            let transaction = Transaction(kind: .moveToPot, amount: item.amount, note: note, date: date)
            transaction.account = account
            transaction.relatedPot = item.pot
            context.insert(transaction)
        }
        try context.save()
        return items.reduce(Decimal.zero) { $0 + $1.amount }
    }
}
