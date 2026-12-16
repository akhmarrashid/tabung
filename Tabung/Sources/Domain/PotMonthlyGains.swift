import Foundation

/// How much one pot gained (or lost) in one calendar month.
struct PotMonthlyGain: Equatable, Sendable {
    /// First moment of the calendar month.
    let month: Date
    /// Net money into the pot that month: deposit splits and moves in, less
    /// moves out. Negative when more left the pot than went in.
    let amount: Decimal
}

extension MoneyCalculator {

    /// Net change of `potId` for each of the last `months` calendar months up
    /// to and including the month of `asOf`, oldest first. Months with no
    /// movement are included with an amount of zero, so the list always has
    /// exactly `months` entries (none when `months` is below 1).
    static func potMonthlyGains(
        potId: UUID,
        transactions: [TransactionSnapshot],
        months: Int = 6,
        asOf: Date,
        calendar: Calendar = .current
    ) -> [PotMonthlyGain] {
        guard months > 0,
              let current = calendar.dateInterval(of: .month, for: asOf)?.start else { return [] }

        var starts: [Date] = []
        for back in stride(from: months - 1, through: 0, by: -1) {
            if let start = calendar.date(byAdding: .month, value: -back, to: current) {
                starts.append(start)
            }
        }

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
        return starts.map { PotMonthlyGain(month: $0, amount: totals[$0] ?? 0) }
    }
}
