import XCTest
@testable import Tabung

/// `MoneyCalculator.runway`: value types only.
final class RunwayTests: XCTestCase {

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

    private let now = Calendar(identifier: .gregorian).date(
        from: DateComponents(timeZone: TimeZone(identifier: "UTC"), year: 2026, month: 12, day: 9))!

    private func runway(_ unallocated: String, _ summaries: [MonthSummary], maxMonths: Int = 3) -> Runway? {
        MoneyCalculator.runway(
            unallocated: d(unallocated), summaries: summaries, asOf: now,
            maxMonths: maxMonths, calendar: calendar
        )
    }

    func testAveragesLastThreeCompleteMonths() {
        let summaries = [
            month(2026, 12, spent: "999"), // current month ignored
            month(2026, 11, spent: "300"),
            month(2026, 10, spent: "200"),
            month(2026, 9, spent: "100"),
            month(2026, 8, spent: "5000"), // outside the window
        ]
        XCTAssertEqual(
            runway("400", summaries),
            Runway(averageMonthlySpend: d("200"), months: d("2"), basisMonths: 3)
        )
    }

    func testQuietMonthInsideWindowCountsAsZero() {
        let summaries = [month(2026, 11, spent: "300"), month(2026, 9, spent: "300")]
        let result = runway("200", summaries)
        XCTAssertEqual(result?.averageMonthlySpend, d("200"))
        XCTAssertEqual(result?.months, d("1"))
        XCTAssertEqual(result?.basisMonths, 3)
    }

    func testNewAccountUsesOnlyMonthsThatExist() {
        let result = runway("150", [month(2026, 11, spent: "100"), month(2026, 12, spent: "50")])
        XCTAssertEqual(result?.basisMonths, 1)
        XCTAssertEqual(result?.months, d("1.5"))
    }

    func testRoundsDownToOneDecimal() {
        XCTAssertEqual(runway("100", [month(2026, 11, spent: "30"), month(2026, 10, spent: "30")], maxMonths: 2)?.months, d("3.3"))
    }

    func testNilWithoutCompleteMonth() {
        XCTAssertNil(runway("100", [month(2026, 12, spent: "50")]))
        XCTAssertNil(runway("100", []))
    }

    func testNilWhenNothingSpent() {
        XCTAssertNil(runway("100", [month(2026, 10, spent: "0"), month(2026, 11, spent: "0")]))
    }

    func testNegativeUnallocatedGivesZeroMonths() {
        XCTAssertEqual(runway("-50", [month(2026, 11, spent: "100")])?.months, 0)
    }
}
