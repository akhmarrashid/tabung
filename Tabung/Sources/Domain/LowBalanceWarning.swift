import Foundation

extension MoneyCalculator {

    /// Whether Unallocated has dropped below the warning threshold.
    ///
    /// A threshold of zero or less means the warning is off. Landing exactly
    /// on the threshold is not low; only strictly below it is.
    static func isLowBalance(unallocated: Decimal, threshold: Decimal) -> Bool {
        threshold > 0 && unallocated < threshold
    }
}
