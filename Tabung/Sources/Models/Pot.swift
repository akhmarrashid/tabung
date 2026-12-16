import Foundation
import SwiftData
import SwiftUI

/// A savings goal inside an account (e.g. "Car", "House").
/// Pot balances are always computed from transaction history — never stored
/// by hand — so they can never drift from the account.
@Model
final class Pot {
    @Attribute(.unique) var id: UUID
    var name: String
    var targetAmount: Decimal
    var icon: String
    var colorHex: String
    var createdAt: Date

    /// A deleted pot that still has history. It's hidden from the UI but kept
    /// so past transactions can still name it. Always holds RM 0.00.
    var isArchived: Bool = false

    /// Position in the account's pot list (lowest first). Ties fall back to
    /// `createdAt`, so pots made before reordering existed keep their order.
    var sortOrder: Int = 0

    /// Optional date to have the target saved by. Only used to show the
    /// monthly amount needed; it never affects balances.
    var targetDate: Date?

    /// Optional free-text reminder of what the pot is for. Display only.
    var note: String = ""

    var account: Account?

    @Relationship(deleteRule: .cascade, inverse: \Allocation.pot)
    var allocations: [Allocation] = []

    init(
        name: String,
        targetAmount: Decimal,
        icon: String = "star.fill",
        colorHex: String = "#FF9500"
    ) {
        self.id = UUID()
        self.name = name
        self.targetAmount = targetAmount
        self.icon = icon
        self.colorHex = colorHex
        self.createdAt = Date()
    }
}

extension Pot: Identifiable {}

extension Pot {
    var themeColor: Color { Color(hex: colorHex) }

    var currentAmount: Decimal {
        guard let account else { return 0 }
        return MoneyCalculator.potBalance(potId: id, transactions: account.snapshot.transactions)
    }

    var targetProgress: Double {
        guard targetAmount > 0 else { return 0 }
        let ratio = currentAmount / targetAmount
        return Double(truncating: ratio as NSNumber)
    }

    /// What to pre-fill when topping this pot up: what it still needs,
    /// capped at the account's Unallocated money. Zero if nothing to move.
    var suggestedTopUp: Decimal {
        guard let account, !isArchived else { return 0 }
        return MoneyCalculator.topUpAmount(
            target: targetAmount,
            balance: currentAmount,
            unallocated: account.unallocated
        )
    }

    /// Money held above the target; zero if the pot is under it or has none.
    var excessAmount: Decimal {
        MoneyCalculator.excessAmount(target: targetAmount, balance: currentAmount)
    }

    /// Amount to save per month to hit the target by `targetDate`.
    /// `nil` with no deadline, nothing left to save, or a passed deadline.
    func requiredMonthly(asOf now: Date = .now) -> Decimal? {
        guard let targetDate else { return nil }
        return MoneyCalculator.requiredMonthly(
            remaining: max(targetAmount - currentAmount, 0),
            deadline: targetDate,
            asOf: now
        )
    }

    var isOverdue: Bool {
        guard let targetDate, !isComplete, targetAmount > 0 else { return false }
        return MoneyCalculator.monthsUntil(targetDate, asOf: .now) == nil
    }

    var isComplete: Bool {
        targetAmount > 0 && currentAmount >= targetAmount
    }
}
