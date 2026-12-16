import XCTest
@testable import Tabung

/// `MoneyCalculator.potMonthlyGains`: value types only.
final class PotMonthlyGainsTests: XCTestCase {

    private let pot = UUID()
    private let other = UUID()

    private var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }

    private func d(_ s: String) -> Decimal { Decimal(string: s)! }

    private func date(_ y: Int, _ m: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: day, hour: 12))!
    }

    private func deposit(_ split: [(UUID, String)], on date: Date) -> TransactionSnapshot {
        TransactionSnapshot(
            id: UUID(), kind: .addMoney, amount: 1000, date: date, note: "",
            relatedPotId: nil,
            allocations: split.map { AllocationItem(potId: $0.0, amount: d($0.1)) }
        )
    }

    private func move(_ kind: TransactionKind, _ amount: String, pot potId: UUID, on date: Date) -> TransactionSnapshot {
        TransactionSnapshot(
            id: UUID(), kind: kind, amount: d(amount), date: date, note: "",
            relatedPotId: potId, allocations: []
        )
    }

    private func gains(_ transactions: [TransactionSnapshot], months: Int = 3) -> [PotMonthlyGain] {
        MoneyCalculator.potMonthlyGains(
            potId: pot, transactions: transactions, months: months,
            asOf: date(2026, 12, 16), calendar: calendar)
    }

    func testNoTransactionsGivesZeroMonthsOldestFirst() {
        let result = gains([])
        XCTAssertEqual(result.map(\.amount), [0, 0, 0])
        XCTAssertEqual(result.map(\.month), [date(2026, 10, 1), date(2026, 11, 1), date(2026, 12, 1)]
            .map { calendar.dateInterval(of: .month, for: $0)!.start })
    }

    func testSumsDepositSplitsAndMovesPerMonth() {
        let result = gains([
            deposit([(pot, "300"), (other, "100")], on: date(2026, 10, 5)),
            move(.moveToPot, "50", pot: pot, on: date(2026, 10, 20)),
            deposit([(pot, "200")], on: date(2026, 12, 1)),
        ])
        XCTAssertEqual(result.map(\.amount), [350, 0, 200])
    }

    func testMovesOutReduceAndCanGoNegative() {
        let result = gains([move(.takeFromPot, "80", pot: pot, on: date(2026, 11, 3))])
        XCTAssertEqual(result.map(\.amount), [0, -80, 0])
    }

    func testIgnoresOtherPotsAndOlderMonths() {
        let result = gains([
            deposit([(other, "500")], on: date(2026, 12, 2)),
            deposit([(pot, "900")], on: date(2026, 5, 2)),
            move(.moveToPot, "40", pot: other, on: date(2026, 11, 2)),
        ])
        XCTAssertEqual(result.map(\.amount), [0, 0, 0])
    }

    func testNonPositiveMonthsGivesNothing() {
        XCTAssertTrue(gains([], months: 0).isEmpty)
    }
}
