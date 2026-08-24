import Foundation
import SwiftData

/// One money movement in an account.
///
/// - `.addMoney`:   external deposit; `allocations` split the amount across pots,
///                  the remainder (if any) lands in Unallocated.
/// - `.spend`:      money leaves the account, always from Unallocated.
/// - `.takeFromPot`:money moves from a pot back to Unallocated (deliberate action).
/// - `.moveToPot`:  money moves from Unallocated into a pot.
@Model
final class Transaction {
    @Attribute(.unique) var id: UUID
    var kind: TransactionKind
    var amount: Decimal
    var note: String
    var date: Date
    var createdAt: Date

    var account: Account?

    /// The pot involved in a `takeFromPot` / `moveToPot` transaction.
    var relatedPot: Pot?

    @Relationship(deleteRule: .cascade, inverse: \Allocation.transaction)
    var allocations: [Allocation] = []

    init(
        kind: TransactionKind,
        amount: Decimal,
        note: String = "",
        date: Date = .now
    ) {
        self.id = UUID()
        self.kind = kind
        self.amount = amount
        self.note = note
        self.date = date
        self.createdAt = Date()
    }
}

extension Transaction: Identifiable {}
