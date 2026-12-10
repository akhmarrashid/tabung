import Foundation

extension MonthSummary {

    /// The part of the month's money in that went into pots, as a whole
    /// percent rounded to the nearest one.
    ///
    /// `nil` when nothing came in, or when nothing net was put into pots, so
    /// the Monthly Summary shows no line rather than "0%". It can pass 100
    /// when the month also moved earlier Unallocated money into pots.
    var savingsRatePercent: Int? {
        guard moneyIn > 0, savedToPots > 0 else { return nil }
        let ratio = (savedToPots / moneyIn * 100).rounded(scale: 0, mode: .plain)
        return NSDecimalNumber(decimal: ratio).intValue
    }
}
