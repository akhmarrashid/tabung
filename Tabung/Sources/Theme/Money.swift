import Foundation

/// Ringgit formatting and parsing helpers.
enum Money {
    static func format(_ value: Decimal) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.locale = Locale(identifier: "ms_MY")
        formatter.currencySymbol = "RM"
        formatter.minimumFractionDigits = 2
        formatter.maximumFractionDigits = 2
        return formatter.string(from: value as NSDecimalNumber) ?? "RM 0.00"
    }

    /// What to show for an amount: the formatted value, or a mask when the
    /// user has chosen to hide balances.
    static func display(_ value: Decimal, hidden: Bool) -> String {
        hidden ? hiddenPlaceholder : format(value)
    }

    /// `@AppStorage` key for the "hide balances" switch on the home screen.
    static let hideBalancesKey = "hideBalances"

    /// `@AppStorage` key for the low-Unallocated warning amount, stored as
    /// `Money.plain` text. Empty means the warning is off.
    static let lowBalanceThresholdKey = "lowBalanceThreshold"

    /// The warning amount from its stored text, or `nil` when off or invalid.
    static func lowBalanceThreshold(from stored: String) -> Decimal? {
        guard let value = parse(stored), value > 0 else { return nil }
        return value
    }

    /// `@AppStorage` key for the monthly spending budget, stored as
    /// `Money.plain` text. Empty means no budget.
    static let monthlyBudgetKey = "monthlySpendingBudget"

    /// The budget from its stored text, or `nil` when unset or invalid.
    static func monthlyBudget(from stored: String) -> Decimal? {
        guard let value = parse(stored), value > 0 else { return nil }
        return value
    }

    static let hiddenPlaceholder = "RM ••••"

    /// Plain, locale-independent decimal ("400.00") — used in inputs & exports.
    static func plain(_ value: Decimal) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.minimumFractionDigits = 2
        formatter.maximumFractionDigits = 2
        formatter.usesGroupingSeparator = false
        return formatter.string(from: value as NSDecimalNumber) ?? "0.00"
    }

    /// Reads an amount typed by the user. Accepts an optional "RM", commas and
    /// spaces, an optional leading "-", digits and at most one ".".
    ///
    /// Returns nil for anything else (letters, "1e3", "5abc", a second ".")
    /// and for more than two decimal places, so a sub-cent amount can never
    /// be saved.
    static func parse(_ text: String) -> Decimal? {
        let cleaned = text
            .replacingOccurrences(of: "RM", with: "")
            .replacingOccurrences(of: ",", with: "")
            .replacingOccurrences(of: " ", with: "")
        var body = Substring(cleaned)
        if body.first == "-" { body = body.dropFirst() }
        let parts = body.split(separator: ".", maxSplits: 1, omittingEmptySubsequences: false)
        guard !parts.isEmpty, parts.count <= 2 else { return nil }
        let whole = String(parts[0])
        let fraction = parts.count == 2 ? String(parts[1]) : ""
        guard whole.count + fraction.count > 0,
              fraction.count <= 2,
              (whole + fraction).allSatisfy({ $0 >= "0" && $0 <= "9" })
        else { return nil }
        let normalised = (cleaned.hasPrefix("-") ? "-" : "")
            + (whole.isEmpty ? "0" : whole)
            + (fraction.isEmpty ? "" : "." + fraction)
        return Decimal(string: normalised, locale: Locale(identifier: "en_US_POSIX"))
    }

    static func rounded(_ value: Decimal, scale: Int = 2, mode: Decimal.RoundingMode = .down) -> Decimal {
        var input = value
        var result = Decimal()
        NSDecimalRound(&result, &input, scale, mode)
        return result
    }

    /// Splits a total into `count` parts, each rounded down to 2 decimal
    /// places, distributing the leftover cents across the first pots.
    static func evenSplit(_ total: Decimal, across count: Int) -> [Decimal] {
        guard count > 0, total > 0 else { return [] }
        let base = rounded(total / Decimal(count), scale: 2, mode: .down)
        var leftover = total - base * Decimal(count)
        let cent = Decimal(string: "0.01")!
        var result: [Decimal] = []
        for _ in 0..<count {
            if leftover >= cent {
                result.append(base + cent)
                leftover -= cent
            } else {
                result.append(base)
            }
        }
        return result
    }
}
