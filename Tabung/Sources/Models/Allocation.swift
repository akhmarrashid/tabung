import Foundation
import SwiftData

/// One slice of a deposit assigned to a specific pot.
/// A single RM800 deposit can have two allocations: Car +400, House +400.
@Model
final class Allocation {
    @Attribute(.unique) var id: UUID
    var amount: Decimal
    var pot: Pot?
    var transaction: Transaction?

    init(amount: Decimal, pot: Pot) {
        self.id = UUID()
        self.amount = amount
        self.pot = pot
    }
}

extension Allocation: Identifiable {}
