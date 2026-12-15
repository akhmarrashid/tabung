import Foundation

// MARK: - Behind schedule
//
// A pot with a target date is "behind" when the amount it recently gained
// each month is below what it needs each month to finish on time.

extension MoneyCalculator {

    /// How much more per month a pot needs than it has recently been
    /// gaining. `nil` when the pot has no monthly need (no deadline, already
    /// full, or deadline passed) or is keeping up with it.
    static func monthlyShortfall(
        requiredMonthly: Decimal?,
        recentMonthly: Decimal
    ) -> Decimal? {
        guard let required = requiredMonthly, required > 0 else { return nil }
        let gap = required - max(recentMonthly, 0)
        return gap > 0 ? gap : nil
    }
}
