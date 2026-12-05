import Foundation

/// Spending in one month that shares the same note, e.g. every "Groceries".
struct SpendGroup: Equatable, Sendable {
    /// The note as first written (trimmed). Empty when spends had no note.
    let note: String
    let total: Decimal
    let count: Int
}

extension MoneyCalculator {

    /// The biggest things spent on in the calendar month containing `month`:
    /// `spend` transactions grouped by note (ignoring case and surrounding
    /// spaces), largest total first, at most `limit` groups. Ties break by
    /// note so the order is stable. Other kinds never count as spending.
    static func topSpends(
        _ transactions: [TransactionSnapshot],
        inMonthOf month: Date,
        limit: Int = 5,
        calendar: Calendar = .current
    ) -> [SpendGroup] {
        guard limit > 0, let interval = calendar.dateInterval(of: .month, for: month) else { return [] }

        var groups: [String: SpendGroup] = [:]
        for transaction in transactions
        where transaction.kind == .spend && interval.contains(transaction.date) {
            let note = transaction.note.trimmingCharacters(in: .whitespacesAndNewlines)
            let key = note.lowercased()
            if let existing = groups[key] {
                groups[key] = SpendGroup(
                    note: existing.note,
                    total: existing.total + transaction.amount,
                    count: existing.count + 1
                )
            } else {
                groups[key] = SpendGroup(note: note, total: transaction.amount, count: 1)
            }
        }

        let sorted = groups.values.sorted {
            $0.total != $1.total ? $0.total > $1.total : $0.note.lowercased() < $1.note.lowercased()
        }
        return Array(sorted.prefix(limit))
    }
}
