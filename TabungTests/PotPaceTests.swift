import XCTest
@testable import Tabung

/// `MoneyCalculator.potPace`: value types only, fixed dates and calendar.
final class PotPaceTests: XCTestCase {

    private let pot = UUID()
    private let other = UUID()

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }

    /// 15 June 2026; the default three-month window starts 15 March.
    private var now: Date { date(2026, 6, 15) }

    private func d(_ s: String) -> Decimal { Decimal(string: s)! }

    private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day))!
    }

    private func deposit(_ amount: String, on date: Date, to potId: UUID? = nil) -> TransactionSnapshot {
        TransactionSnapshot(
            id: UUID(), kind: .addMoney, amount: d(amount), date: date, note: "",
            relatedPotId: nil,
            allocations: [AllocationItem(potId: potId ?? pot, amount: d(amount))]
        )
    }

    private func transfer(_ kind: TransactionKind, _ amount: String, on date: Date) -> TransactionSnapshot {
        TransactionSnapshot(
            id: UUID(), kind: kind, amount: d(amount), date: date, note: "",
            relatedPotId: pot, allocations: []
        )
    }

    private func pace(target: String, _ transactions: [TransactionSnapshot]) -> PotPace {
        MoneyCalculator.potPace(
            pot: PotSnapshot(id: pot, targetAmount: d(target), colorHex: "#FF9500"),
            transactions: transactions,
            asOf: now,
            calendar: calendar
        )
    }

    func testAveragesTheLastThreeMonths() {
        let result = pace(target: "2000", [
            deposit("200", on: date(2026, 3, 7)), // before the window: counts in the balance only
            deposit("300", on: date(2026, 4, 10)),
            transfer(.moveToPot, "300", on: date(2026, 5, 10)),
            deposit("999", on: date(2026, 5, 20), to: other) // another pot
        ])
        XCTAssertEqual(result, PotPace(remaining: d("1200"), monthlyRate: d("200"), monthsToTarget: 6))
    }

    func testNewPotIsAveragedOverTheTimeItHasExisted() {
        let result = pace(target: "2000", [deposit("500", on: date(2026, 6, 1))])
        XCTAssertEqual(result, PotPace(remaining: d("1500"), monthlyRate: d("500"), monthsToTarget: 3))
    }

    func testRateIsRoundedToSenAndMonthsRoundUp() {
        let result = pace(target: "1000", [
            deposit("100", on: date(2026, 2, 1)),
            deposit("250", on: date(2026, 4, 1)),
            deposit("250", on: date(2026, 5, 1))
        ])
        // 500 / 3 = 166.666… → 166.67; 400 / 166.67 = 2.4 → 3 months.
        XCTAssertEqual(result, PotPace(remaining: d("400"), monthlyRate: d("166.67"), monthsToTarget: 3))
    }

    func testShrinkingPotHasNoEstimate() {
        let result = pace(target: "5000", [
            deposit("1000", on: date(2026, 1, 1)),
            deposit("100", on: date(2026, 4, 1)),
            transfer(.takeFromPot, "300", on: date(2026, 5, 1))
        ])
        XCTAssertEqual(result.remaining, d("4200"))
        XCTAssertEqual(result.monthlyRate, d("-66.67"))
        XCTAssertNil(result.monthsToTarget)
    }

    func testNoRecentActivityHasNoEstimate() {
        let result = pace(target: "5000", [deposit("1000", on: date(2025, 12, 1))])
        XCTAssertEqual(result, PotPace(remaining: d("4000"), monthlyRate: 0, monthsToTarget: nil))
    }

    func testReachedTarget() {
        let result = pace(target: "500", [deposit("600", on: date(2026, 5, 1))])
        XCTAssertEqual(result.remaining, 0)
        XCTAssertEqual(result.monthsToTarget, 0)
    }

    func testNoTarget() {
        let result = pace(target: "0", [deposit("600", on: date(2026, 5, 1))])
        XCTAssertEqual(result.remaining, 0)
        XCTAssertNil(result.monthsToTarget)
    }

    func testEmptyPot() {
        XCTAssertEqual(pace(target: "1000", []), PotPace(remaining: d("1000"), monthlyRate: 0, monthsToTarget: nil))
        XCTAssertEqual(pace(target: "0", []), PotPace(remaining: 0, monthlyRate: 0, monthsToTarget: nil))
    }

    func testFutureTransactionsDoNotCountTowardsPace() {
        let result = pace(target: "2000", [
            deposit("500", on: date(2026, 6, 1)),
            deposit("700", on: date(2026, 7, 1))
        ])
        XCTAssertEqual(result.monthlyRate, d("500"))
    }
}
