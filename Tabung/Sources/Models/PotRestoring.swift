import Foundation
import SwiftData

/// Brings a deleted (archived) pot back.
///
/// Archiving always leaves the pot at zero, so restoring only flips
/// `isArchived` and puts the pot at the end of the account's list. No
/// transaction is written and no balance changes; the pot's old history
/// is still there under its name.
enum PotRestoring {

    static func restore(_ pot: Pot, in context: ModelContext? = nil) throws {
        guard pot.isArchived else { return }
        guard let account = pot.account else {
            throw TransactionEditError(message: "\(pot.name) no longer belongs to an account.")
        }
        let lastOrder = account.activePots.map(\.sortOrder).max() ?? -1
        pot.sortOrder = lastOrder + 1
        pot.isArchived = false
        try context?.save()
    }
}
