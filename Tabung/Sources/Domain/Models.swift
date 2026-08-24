import Foundation

// MARK: - Transaction kinds
//
// `addMoney`   — external money coming in; split across pots, remainder = Unallocated.
// `spend`      — money going out; always comes from Unallocated.
// `takeFromPot`— deliberately moving money from a pot back to Unallocated.
// `moveToPot`  — deliberately moving Unallocated money into a pot.
enum TransactionKind: String, Codable, CaseIterable, Sendable {
    case addMoney
    case spend
    case takeFromPot
    case moveToPot
}

// MARK: - Value snapshots
//
// These are the only types the money math touches. They carry no SwiftData /
// SwiftUI dependencies, so the same rules can be ported to Android later
// without touching a line of UI code.

struct AccountSnapshot: Sendable {
    let id: UUID
    let initialBalance: Decimal
    let pots: [PotSnapshot]
    let transactions: [TransactionSnapshot]
}

struct PotSnapshot: Sendable {
    let id: UUID
    let targetAmount: Decimal
    let colorHex: String
}

struct TransactionSnapshot: Sendable {
    let id: UUID
    let kind: TransactionKind
    let amount: Decimal
    let date: Date
    let note: String
    /// Pot involved in a takeFromPot / moveToPot transaction.
    let relatedPotId: UUID?
    let allocations: [AllocationItem]
}

struct AllocationItem: Sendable {
    let potId: UUID
    let amount: Decimal
}
