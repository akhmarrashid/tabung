import XCTest
@testable import Tabung

/// `MoneyCalculator.monthlyAverages`: value types only.
final class MonthlyAveragesTests: XCTestCase {

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }

    private func d(_ s: String) -> Decimal { Decimal(string: s)! }

    private func month(_ year: Int, _ month: Int, in moneyIn: String = "0", spent: String = "0", saved: String = "0") -> MonthSummary {
        MonthSummary(
            month: calendar.date(from: DateComponents(year: year, month: month, day: 1))!,
            moneyIn: d(moneyIn), spent: d(spent), savedToPots: d(saved)
        )
    }

    private let now = Calendar(identifier: .gregorian).date(
        from: DateComponents(timeZone: TimeZone(identifier: "UTC"), year: 2026, month: 12, day: 9))!

    private func averages(_ summaries: [MonthSummary], maxMonths: Int = 3) -> MonthlyAverages? {
        MoneyCalculator.monthlyAverages(summaries, asOf: now, maxMonths: maxMonths, calendar: calendar)
    }

    func testAveragesLastThreeCompleteMonths() {
        let result = averages([
            month(2026, 12, in: "9999", spent: "999", saved: "999"), // current month ignored
            month(2026, 11, in: "3000", spent: "300", saved: "600"),
            month(2026, 10, in: "3000", spent: "200", saved: "300"),
            month(2026, 9, in: "3000", spent: "100", saved: "0"),
            month(2026, 8, in: "9000", spent: "5000", saved: "5000"), // outside the window
        ])
        XCTAssertEqual(result, MonthlyAverages(moneyIn: d("3000"), spent: d("200"), savedToPots: d("300"), basisMonths: 3))
    }

    func testWindowStartsAtFirstActiveMonth() {
        let result = averages([
            month(2026, 11, in: "400", spent: "100", saved: "200"),
            month(2026, 10, in: "200", spent: "50", saved: "0"),
        ])
        XCTAssertEqual(result?.basisMonths, 2)
        XCTAssertEqual(result?.moneyIn, d("300"))
        XCTAssertEqual(result?.spent, d("75"))
        XCTAssertEqual(result?.savedToPots, d("100"))
    }

    func testQuietMonthsInsideWindowCountAsZero() {
        let result = averages([
            month(2026, 11, spent: "90"),
            month(2026, 9, spent: "90"),
        ])
        XCTAssertEqual(result?.basisMonths, 3)
        XCTAssertEqual(result?.spent, d("60"))
    }

    func testRoundsToSen() {
        let result = averages([
            month(2026, 11, spent: "100"),
            month(2026, 10, spent: "0"),
            month(2026, 9, spent: "0"),
        ])
        XCTAssertEqual(result?.spent, d("33.33"))
    }

    func testNegativeSavingsAverageStaysNegative() {
        let result = averages([
            month(2026, 11, saved: "-100"),
            month(2026, 10, saved: "0"),
        ])
        XCTAssertEqual(result?.savedToPots, d("-50"))
    }

    func testNilWithoutACompleteMonth() {
        XCTAssertNil(averages([]))
        XCTAssertNil(averages([month(2026, 12, in: "100")]))
    }

    func testRespectsMaxMonths() {
        let result = averages([
            month(2026, 11, spent: "100"),
            month(2026, 10, spent: "300"),
        ], maxMonths: 1)
        XCTAssertEqual(result?.basisMonths, 1)
        XCTAssertEqual(result?.spent, d("100"))
    }
}
