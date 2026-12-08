import XCTest
@testable import Tabung

/// `MoneyCalculator.spendingChange`: value types only.
final class SpendingChangeTests: XCTestCase {

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }

    private func d(_ s: String) -> Decimal { Decimal(string: s)! }

    private func month(_ year: Int, _ month: Int, spent: String) -> MonthSummary {
        MonthSummary(
            month: calendar.date(from: DateComponents(year: year, month: month, day: 1))!,
            moneyIn: 0, spent: d(spent), savedToPots: 0
        )
    }

    private func change(_ summaries: [MonthSummary], _ year: Int, _ m: Int) -> SpendingChange? {
        let date = calendar.date(from: DateComponents(year: year, month: m, day: 15))!
        return MoneyCalculator.spendingChange(in: summaries, forMonthOf: date, calendar: calendar)
    }

    func testSpendingUp() {
        let result = change([month(2026, 5, spent: "150"), month(2026, 4, spent: "100")], 2026, 5)
        XCTAssertEqual(result, SpendingChange(previousSpent: d("100"), difference: d("50"), percent: 50))
    }

    func testSpendingDown() {
        let result = change([month(2026, 5, spent: "75"), month(2026, 4, spent: "100")], 2026, 5)
        XCTAssertEqual(result?.difference, d("-25"))
        XCTAssertEqual(result?.percent, -25)
    }

    func testPercentRounds() {
        let result = change([month(2026, 5, spent: "200"), month(2026, 4, spent: "300")], 2026, 5)
        XCTAssertEqual(result?.percent, -33)
    }

    func testNoPercentWhenPreviousMonthHadNoSpending() {
        let result = change([month(2026, 5, spent: "80"), month(2026, 4, spent: "0")], 2026, 5)
        XCTAssertEqual(result?.difference, d("80"))
        XCTAssertNil(result?.percent)
    }

    func testNilWithoutPreviousMonth() {
        XCTAssertNil(change([month(2026, 5, spent: "80")], 2026, 5))
    }

    func testGapMonthDoesNotCompareWithOlderMonth() {
        XCTAssertNil(change([month(2026, 5, spent: "80"), month(2026, 3, spent: "100")], 2026, 5))
    }

    func testAcrossYearBoundary() {
        let result = change([month(2026, 1, spent: "120"), month(2025, 12, spent: "100")], 2026, 1)
        XCTAssertEqual(result?.percent, 20)
    }
}
