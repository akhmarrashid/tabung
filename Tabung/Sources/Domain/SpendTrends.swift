import Foundation

/// One of a month's biggest spends, with what the same note cost the month before.
struct SpendTrend: Equatable, Sendable {
    let group: SpendGroup
    /// Total spent on the same note in the previous calendar month (0 if none).
    let previousTotal: Decimal
    /// This month less last month. Positive means more was spent.
    var change: Decimal { group.total - previousTotal }
    /// False when there was nothing under this note last month, so a
    /// comparison would mean nothing.
    var hasPrevious: Bool { previousTotal > 0 }
}

extension MoneyCalculator {

    /// `topSpends` for the month containing `month`, each compared with the
    /// same note (ignoring case and surrounding spaces) in the month before.
    static func spendTrends(
        _ transactions: [TransactionSnapshot],
        inMonthOf month: Date,
        limit: Int = 5,
        calendar: Calendar = .current
    ) -> [SpendTrend] {
        let current = topSpends(transactions, inMonthOf: month, limit: limit, calendar: calendar)
        guard !current.isEmpty, let previousMonth = calendar.date(byAdding: .month, value: -1, to: month) else {
            return current.map { SpendTrend(group: $0, previousTotal: 0) }
        }
        let previous = topSpends(transactions, inMonthOf: previousMonth, limit: Int.max, calendar: calendar)
        var previousByNote: [String: Decimal] = [:]
        for group in previous { previousByNote[group.note.lowercased()] = group.total }
        return current.map {
            SpendTrend(group: $0, previousTotal: previousByNote[$0.note.lowercased()] ?? 0)
        }
    }
}
