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

    var isComplete: Bool {
        targetAmount > 0 && currentAmount >= targetAmount
    }
}
