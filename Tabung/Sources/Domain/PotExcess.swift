import Foundation

// MARK: - Extra savings
//
// A pot can hold more than its target (for example after a big deposit).
// The extra can be released back to Unallocated through an ordinary
// "move out of pot" transaction.

extension MoneyCalculator {

    /// How much a pot holds above its target. Zero when the pot has no
    /// target (a target of zero or less means "no goal") or hasn't reached it.
    static func excessAmount(target: Decimal, balance: Decimal) -> Decimal {
        guard target > 0 else { return 0 }
        return max(balance - target, 0)
    }
}
