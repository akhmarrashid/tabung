import SwiftUI

/// The five kinds of money movement the app can record.
enum EntryKind: String, CaseIterable, Identifiable {
    case addMoney
    case addUnallocated
    case spend
    case takeFromPot
    case moveToPot

    var id: String { rawValue }

    var title: String {
        switch self {
        case .addMoney: "Add Money"
        case .addUnallocated: "Add to Unallocated"
        case .spend: "Spend"
        case .takeFromPot: "Move Out of Pot"
        case .moveToPot: "Move Into Pot"
        }
    }

    var symbol: String {
        switch self {
        case .addMoney: "plus.circle.fill"
        case .addUnallocated: "circle.dashed"
        case .spend: "cart.fill"
        case .takeFromPot: "arrow.left.circle.fill"
        case .moveToPot: "arrow.right.circle.fill"
        }
    }

    var transactionKind: TransactionKind {
        switch self {
        case .addMoney, .addUnallocated: .addMoney
        case .spend: .spend
        case .takeFromPot: .takeFromPot
        case .moveToPot: .moveToPot
        }
    }

    /// takeFromPot / moveToPot need a single pot picker.
    var needsPot: Bool { self == .takeFromPot || self == .moveToPot }

    /// addMoney shows the per-pot split allocator.
    var allocatesToPots: Bool { self == .addMoney }
}
