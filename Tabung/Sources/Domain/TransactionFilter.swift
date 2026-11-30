import Foundation

/// Narrows a list of transactions by kind, pot and free-text search.
///
/// Pure value logic so it can be tested without SwiftData and ported
/// alongside `MoneyCalculator`. An empty filter matches everything.
struct TransactionFilter: Equatable, Sendable {
    /// Only transactions of this kind; `nil` for any kind.
    var kind: TransactionKind?
    /// Only transactions that move money into or out of this pot.
    var potId: UUID?
    /// Matched against the note, the names of pots the transaction touches,
    /// and the amount (e.g. "120" matches RM 120.50). Case- and
    /// accent-insensitive; surrounding spaces are ignored.
    var query: String = ""

    var isActive: Bool {
        kind != nil || potId != nil || !trimmedQuery.isEmpty
    }

    private var trimmedQuery: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// - Parameter potNames: names to search by, keyed by pot id.
    func matches(_ transaction: TransactionSnapshot, potNames: [UUID: String] = [:]) -> Bool {
        if let kind, transaction.kind != kind { return false }
        if let potId, !transaction.touches(potId: potId) { return false }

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
