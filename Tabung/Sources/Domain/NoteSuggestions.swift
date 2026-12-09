import Foundation

extension MoneyCalculator {

    /// Notes worth offering while typing a new spend: the notes of past
    /// `spend` transactions, most used first (ignoring case and surrounding
    /// spaces), then most recently used, then alphabetical. Shown with the
    /// spelling of the latest use.
    ///
    /// A non-empty `query` keeps only notes containing it (ignoring case).
    /// A note identical to the query is left out, since there is nothing
    /// left to complete. Empty notes are never suggested.
    static func noteSuggestions(
        _ transactions: [TransactionSnapshot],
        matching query: String = "",
        limit: Int = 5
    ) -> [String] {
        guard limit > 0 else { return [] }

        var groups: [String: (note: String, count: Int, latest: Date)] = [:]
        for transaction in transactions where transaction.kind == .spend {
            let note = transaction.note.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !note.isEmpty else { continue }
            let key = note.lowercased()
            if var entry = groups[key] {
                entry.count += 1
                if transaction.date >= entry.latest {
                    entry.latest = transaction.date
                    entry.note = note
                }
                groups[key] = entry
            } else {
                groups[key] = (note, 1, transaction.date)
            }
        }

        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return groups
            .filter { needle.isEmpty || ($0.key.contains(needle) && $0.key != needle) }
            .values
            .sorted {
                if $0.count != $1.count { return $0.count > $1.count }
                if $0.latest != $1.latest { return $0.latest > $1.latest }
                return $0.note.lowercased() < $1.note.lowercased()
            }
            .prefix(limit)
            .map(\.note)
    }
}
