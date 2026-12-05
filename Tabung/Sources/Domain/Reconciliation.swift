import Foundation

// MARK: - Matching the bank
//
// Tabung's balance for an account drifts from the bank's when something is
// missed (a fee, interest, a forgotten coffee). Rather than ever setting a
// balance, the difference is recorded as one ordinary transaction.

/// The transaction that brings Tabung's balance for an account in line
/// with the bank's.
struct BalanceAdjustment: Equatable, Sendable {
    /// `.addMoney` when the bank holds more than Tabung, `.spend` when it
    /// holds less. Either way the money lands in or leaves Unallocated.
    let kind: TransactionKind
    /// Always above zero.
    let amount: Decimal
}

extension MoneyCalculator {

    /// What to record so `appBalance` becomes `bankBalance`; `nil` when
    /// they already match.
    static func balanceAdjustment(from appBalance: Decimal, to bankBalance: Decimal) -> BalanceAdjustment? {
        let difference = bankBalance - appBalance
        if difference > 0 {
            return BalanceAdjustment(kind: .addMoney, amount: difference)
        }
        if difference < 0 {
            return BalanceAdjustment(kind: .spend, amount: -difference)
        }
        return nil
    }
}
