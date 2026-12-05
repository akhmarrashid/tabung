import Foundation
import SwiftData

/// A real bank account. Its money is split across `pots` plus whatever is
/// still `unallocated` (spendable) at any moment.
@Model
final class Account {
    @Attribute(.unique) var id: UUID
    var name: String
    var bankName: String
    var icon: String
    var colorHex: String
    var initialBalance: Decimal
    var createdAt: Date

    @Relationship(deleteRule: .cascade, inverse: \Pot.account)
    var pots: [Pot] = []

    @Relationship(deleteRule: .cascade, inverse: \Transaction.account)
    var transactions: [Transaction] = []

    init(
        name: String,
        bankName: String = "",
        icon: String = "building.columns.fill",
        colorHex: String = "#1A73E8",
        initialBalance: Decimal = 0
    ) {
        self.id = UUID()
        self.name = name
        self.bankName = bankName
        self.icon = icon
        self.colorHex = colorHex
        self.initialBalance = initialBalance
        self.createdAt = Date()
    }
}

extension Account: Identifiable {}

extension Account {
    /// Pots to show and pick from: not deleted, in the user's chosen order
    /// (oldest first where no order was chosen).
    ///
    /// Balance math uses `pots` (which includes archived ones) so history
    /// that mentions a deleted pot still adds up.
    var activePots: [Pot] {
        pots.filter { !$0.isArchived }.sorted {
            $0.sortOrder != $1.sortOrder ? $0.sortOrder < $1.sortOrder : $0.createdAt < $1.createdAt
        }
    }

    /// The latest deposit that put money into at least one pot that hasn't
    /// been deleted: what "Last split" on Add Money copies.
    ///
    /// - Parameter excludedID: a transaction to skip, e.g. the one being edited.
    func lastSplitDeposit(excluding excludedID: UUID? = nil) -> Transaction? {
        transactions
            .filter { transaction in
                transaction.kind == .addMoney
                    && transaction.id != excludedID
                    && transaction.allocations.contains { allocation in
                        guard let pot = allocation.pot else { return false }
                        return !pot.isArchived && allocation.amount > 0
                    }
            }
            .max { ($0.date, $0.createdAt) < ($1.date, $1.createdAt) }
    }
}
