import XCTest
@testable import Tabung

/// `MoneyCalculator.yearSummary`: value types only.
final class YearSummaryTests: XCTestCase {

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }

    private func d(_ s: String) -> Decimal { Decimal(string: s)! }

    private func date(_ year: Int, _ month: Int, _ day: Int = 1) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day))!
    }

    private func month(_ year: Int, _ month: Int, in moneyIn: String = "0", spent: String = "0", saved: String = "0") -> MonthSummary {
        MonthSummary(month: date(year, month), moneyIn: d(moneyIn), spent: d(spent), savedToPots: d(saved))
    }

    func testAddsUpOnlyTheRequestedYear() {
        let result = MoneyCalculator.yearSummary([
            month(2026, 12, in: "1000", spent: "200", saved: "500"),
            month(2026, 3, in: "2000", spent: "300", saved: "-100"),
            month(2025, 12, in: "9999", spent: "9999", saved: "9999"),
        ], forYearOf: date(2026, 6, 15), calendar: calendar)
        XCTAssertEqual(result, YearSummary(
            year: 2026, moneyIn: d("3000"), spent: d("500"), savedToPots: d("400"), activeMonths: 2))
        XCTAssertEqual(result?.net, d("2500"))
    }

    func testNilWhenYearHasNoActivity() {
        let result = MoneyCalculator.yearSummary(
            [month(2025, 5, in: "100")], forYearOf: date(2026, 1, 1), calendar: calendar)
        XCTAssertNil(result)
        XCTAssertNil(MoneyCalculator.yearSummary([], forYearOf: date(2026, 1, 1), calendar: calendar))
    }

    func testNetCanBeNegative() {
        let result = MoneyCalculator.yearSummary(
            [month(2026, 1, in: "100", spent: "250")], forYearOf: date(2026, 1, 1), calendar: calendar)
        XCTAssertEqual(result?.net, d("-150"))
    }
}
