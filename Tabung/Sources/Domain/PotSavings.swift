import Foundation

/// What one pot gained (or lost) in a month.
struct PotSaving: Equatable, Sendable {
    let potId: UUID
    /// Net money into the pot: deposit splits and moves in, less moves out.
    let amount: Decimal
}

extension MoneyCalculator {

    /// How much each pot gained or lost in the calendar month containing
    /// `month`, largest gain first. Pots that ended the month unchanged are
    /// left out. Ties break by pot id so the order is stable.
    ///
    /// The amounts add up to `MonthSummary.savedToPots` for the same month.
    static func potSavings(
        _ transactions: [TransactionSnapshot],
        inMonthOf month: Date,
        calendar: Calendar = .current
    ) -> [PotSaving] {
        guard let interval = calendar.dateInterval(of: .month, for: month) else { return [] }

        var totals: [UUID: Decimal] = [:]
        for transaction in transactions where interval.contains(transaction.date) {
            for allocation in transaction.allocations {
                totals[allocation.potId, default: 0] += allocation.amount
            }
            if let potId = transaction.relatedPotId {
                switch transaction.kind {
                case .moveToPot: totals[potId, default: 0] += transaction.amount
                case .takeFromPot: totals[potId, default: 0] -= transaction.amount
                case .addMoney, .spend: break
                }
            }
        }

        return totals
            .filter { $0.value != 0 }
            .map { PotSaving(potId: $0.key, amount: $0.value) }
            .sorted {
                $0.amount != $1.amount ? $0.amount > $1.amount : $0.potId.uuidString < $1.potId.uuidString
            }
    }
}
