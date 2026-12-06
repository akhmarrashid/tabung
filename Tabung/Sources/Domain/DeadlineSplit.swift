import Foundation

// MARK: - Splitting a deposit by pot deadlines
//
// "On track" on Add Money sends each pot with a target date the monthly
// amount it needs to reach its target in time.

extension MoneyCalculator {

    /// How much of a deposit of `amount` each pot gets so pots with a
    /// deadline stay on track. `needs` lists each pot's monthly need, in the
    /// order the pots are shown.
    ///
    /// Pots are served in that order: each gets its full need while money is
    /// left, the next pot gets what remains, and later pots get nothing once
    /// the deposit is used up. Whatever is left over stays unallocated.
    /// Pots with no need (zero or less) are skipped.
    static func deadlineSplit(
        needs: [AllocationItem],
        for amount: Decimal
    ) -> [AllocationItem] {
        guard amount > 0 else { return [] }
        var left = amount
        var result: [AllocationItem] = []
        for need in needs where need.amount > 0 {
            guard left > 0 else { break }
            let share = min(need.amount, left)
            result.append(AllocationItem(potId: need.potId, amount: share))
            left -= share
        }
        return result
    }
}
