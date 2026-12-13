import Foundation

/// The month a pot gained the most.
struct BestSavingMonth: Equatable, Sendable {
    /// First moment of the calendar month.
    let month: Date
    /// Net money into the pot that month.
    let amount: Decimal
}

extension MoneyCalculator {

    /// The calendar month in which `potId` gained the most (deposit splits and
    /// moves in, less moves out). Nil when no month had a net gain. Ties go
    /// to the earlier month.
    static func bestSavingMonth(
        potId: UUID,
        transactions: [TransactionSnapshot],
        calendar: Calendar = .current
    ) -> BestSavingMonth? {
        var totals: [Date: Decimal] = [:]
        for transaction in transactions {
            guard let start = calendar.dateInterval(of: .month, for: transaction.date)?.start else { continue }
            for allocation in transaction.allocations where allocation.potId == potId {
                totals[start, default: 0] += allocation.amount
            }
            if transaction.relatedPotId == potId {
                switch transaction.kind {
                case .moveToPot: totals[start, default: 0] += transaction.amount
                case .takeFromPot: totals[start, default: 0] -= transaction.amount
                case .addMoney, .spend: break
                }
            }
        }
        return totals
            .filter { $0.value > 0 }
            .map { BestSavingMonth(month: $0.key, amount: $0.value) }
            .min { $0.amount != $1.amount ? $0.amount > $1.amount : $0.month < $1.month }
    }
}
