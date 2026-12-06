import Foundation

/// A span of whole days, both ends included. Used to filter by date.
struct TransactionDateRange: Equatable, Sendable {
    var start: Date
    var end: Date

    /// Whether `date` falls on a day inside the range. Times of day are
    /// ignored, so a transaction late on the last day is still included.
    func contains(_ date: Date, calendar: Calendar = .current) -> Bool {
        let day = calendar.startOfDay(for: date)
        let first = calendar.startOfDay(for: min(start, end))
        let last = calendar.startOfDay(for: max(start, end))
        return day >= first && day <= last
    }

    /// The calendar month `monthOffset` months from the one containing
    /// `date` (0 = this month, -1 = last month), first to last day.
    static func month(
        containing date: Date,
        monthOffset: Int = 0,
        calendar: Calendar = .current
    ) -> TransactionDateRange {
        let thisMonth = calendar.dateInterval(of: .month, for: date)?.start ?? calendar.startOfDay(for: date)
        let first = calendar.date(byAdding: .month, value: monthOffset, to: thisMonth) ?? thisMonth
        let next = calendar.date(byAdding: .month, value: 1, to: first) ?? first
        let last = calendar.date(byAdding: .day, value: -1, to: next) ?? first
        return TransactionDateRange(start: first, end: last)
    }
}

/// Narrows a list of transactions by kind, pot, date range and free-text search.
///
/// Pure value logic so it can be tested without SwiftData and ported
/// alongside `MoneyCalculator`. An empty filter matches everything.
struct TransactionFilter: Equatable, Sendable {
    /// Only transactions of this kind; `nil` for any kind.
    var kind: TransactionKind?
    /// Only transactions that move money into or out of this pot.
    var potId: UUID?
    /// Only transactions on a day inside this range; `nil` for any date.
    var dateRange: TransactionDateRange?
    /// Matched against the note, the names of pots the transaction touches,
    /// and the amount (e.g. "120" matches RM 120.50). Case- and
    /// accent-insensitive; surrounding spaces are ignored.
    var query: String = ""

    var isActive: Bool {
        kind != nil || potId != nil || dateRange != nil || !trimmedQuery.isEmpty
    }

    private var trimmedQuery: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// - Parameter potNames: names to search by, keyed by pot id.
    func matches(
        _ transaction: TransactionSnapshot,
        potNames: [UUID: String] = [:],
        calendar: Calendar = .current
    ) -> Bool {
        if let kind, transaction.kind != kind { return false }
        if let potId, !transaction.touches(potId: potId) { return false }
        if let dateRange, !dateRange.contains(transaction.date, calendar: calendar) { return false }

        let query = trimmedQuery
        guard !query.isEmpty else { return true }

        let options: String.CompareOptions = [.caseInsensitive, .diacriticInsensitive]
        if transaction.note.range(of: query, options: options) != nil { return true }

        let touchedPots = [transaction.relatedPotId].compactMap { $0 } + transaction.allocations.map(\.potId)
        if touchedPots.contains(where: { potNames[$0]?.range(of: query, options: options) != nil }) {
            return true
        }

        // Amounts: a query that is just a number ("1,200", "RM 120.50")
        // matches any amount whose digits contain it.
        if let amount = Self.amountQuery(query) {
            return "\(transaction.amount)".contains("\(amount)")
        }

        return false
    }

    /// The query as a number, ignoring "RM", commas and spaces; `nil` if it
    /// contains anything else.
    private static func amountQuery(_ query: String) -> Decimal? {
        var text = query.uppercased()
        if text.hasPrefix("RM") { text.removeFirst(2) }
        text.removeAll { $0 == "," || $0.isWhitespace }
        guard !text.isEmpty, text.allSatisfy({ $0.isASCII && ($0.isNumber || $0 == ".") }) else { return nil }
        return Decimal(string: text, locale: Locale(identifier: "en_US_POSIX"))
    }
}
