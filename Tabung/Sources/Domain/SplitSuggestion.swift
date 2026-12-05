import Foundation

// MARK: - Repeating a deposit split
//
// "Last split" on Add Money copies how the previous deposit was shared out
// across pots, fitted to the new amount.

extension MoneyCalculator {

    /// `previous` (the pot split of a deposit of `previousAmount`) fitted to
    /// a new deposit of `amount`.
    ///
    /// - When the old split fits in `amount`, the same RM amounts are kept,
    ///   so a bigger salary still sends the usual amounts to each pot and
    ///   the extra stays unallocated.
    /// - When it doesn't fit, each pot gets the same share of the deposit
    ///   it had last time, rounded down to the sen, so the split never adds
    ///   up to more than `amount`. Pots that would get nothing are dropped.
    static func repeatSplit(
        _ previous: [AllocationItem],
        of previousAmount: Decimal,
        for amount: Decimal
    ) -> [AllocationItem] {
        let positive = previous.filter { $0.amount > 0 }
        guard amount > 0, !positive.isEmpty else { return [] }

        let previousTotal = positive.reduce(Decimal.zero) { $0 + $1.amount }
        if previousTotal <= amount { return positive }

        // A split can't be bigger than its deposit, but guard anyway so the
        // result can never exceed `amount`.
        let base = max(previousAmount, previousTotal)
        return positive.compactMap { item in
            let scaled = (item.amount * amount / base).rounded(scale: 2, mode: .down)
            return scaled > 0 ? AllocationItem(potId: item.potId, amount: scaled) : nil
        }
    }
}
