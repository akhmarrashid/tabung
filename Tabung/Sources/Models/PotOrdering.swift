import Foundation
import SwiftData

/// Reordering of an account's pots. Order is cosmetic: it never touches
/// balances or transactions.
enum PotOrdering {

    /// Moves pots as SwiftUI's `onMove` describes it (indices into
    /// `account.activePots`) and renumbers every active pot 0, 1, 2, …
    static func move(
        in account: Account,
        from source: IndexSet,
        to destination: Int,
        context: ModelContext? = nil
    ) {
        var ordered = account.activePots
        let moving = source.sorted().map { ordered[$0] }
        let insertAt = destination - source.filter { $0 < destination }.count
        for index in source.sorted(by: >) { ordered.remove(at: index) }
        ordered.insert(contentsOf: moving, at: min(max(insertAt, 0), ordered.count))
        for (position, pot) in ordered.enumerated() { pot.sortOrder = position }
        try? context?.save()
    }
}
