import SwiftUI

/// The kinds of money movement the app can record.
///
/// `spendFromPot` is a shortcut, not a stored kind: it is saved through
/// `PotSpending` as a move out of the pot plus a spend.
enum EntryKind: String, CaseIterable, Identifiable {
    case addMoney
    case addUnallocated
    case spend
    case spendFromPot
    case takeFromPot
    case moveToPot

    var id: String { rawValue }

    /// The form used to edit an existing transaction. Deposits always open
    /// in the split allocator, so a deposit with no split can still be
    /// assigned to pots later.
    init(transaction: Transaction) {
        switch transaction.kind {
        case .addMoney: self = .addMoney
        case .spend: self = .spend
        case .takeFromPot: self = .takeFromPot
        case .moveToPot: self = .moveToPot
        }
    }

    /// The form for a new transaction like `transaction`. A deposit that
    /// wasn't split repeats as Add to Unallocated.
    init(repeating transaction: Transaction) {
        if transaction.kind == .addMoney, transaction.allocations.isEmpty {
            self = .addUnallocated
        } else {
            self = EntryKind(transaction: transaction)
        }
    }

    /// Whether `transaction` can be repeated: not one that moved money into
    /// or out of a deleted pot (such as the transfer that closed it).
    static func canRepeat(_ transaction: Transaction) -> Bool {
        !(transaction.relatedPot?.isArchived ?? false)
    }

    /// Navigation title when editing an existing transaction.
    var editTitle: String {
        switch self {
        case .addMoney, .addUnallocated: "Edit Deposit"
        case .spend, .spendFromPot: "Edit Spending"
        case .takeFromPot: "Edit Move Out of Pot"
        case .moveToPot: "Edit Move Into Pot"
        }
    }

    var title: String {
        switch self {
        case .addMoney: "Add Money"
        case .addUnallocated: "Add to Unallocated"
        case .spend: "Spend"
        case .spendFromPot: "Spend From Pot"
        case .takeFromPot: "Move Out of Pot"
        case .moveToPot: "Move Into Pot"
        }
    }

    var symbol: String {
        switch self {
        case .addMoney: "plus.circle.fill"
        case .addUnallocated: "circle.dashed"
        case .spend: "cart.fill"
        case .spendFromPot: "cart.badge.minus"
        case .takeFromPot: "arrow.left.circle.fill"
        case .moveToPot: "arrow.right.circle.fill"
        }
    }

    var transactionKind: TransactionKind {
        switch self {
        case .addMoney, .addUnallocated: .addMoney
        case .spend, .spendFromPot: .spend
        case .takeFromPot: .takeFromPot
        case .moveToPot: .moveToPot
        }
    }

    /// spendFromPot / takeFromPot / moveToPot need a single pot picker.
    var needsPot: Bool { self == .spendFromPot || self == .takeFromPot || self == .moveToPot }

    /// Kinds whose amount comes out of the chosen pot.
    var takesFromPot: Bool { self == .spendFromPot || self == .takeFromPot }

    /// addMoney shows the per-pot split allocator.
    var allocatesToPots: Bool { self == .addMoney }
}
