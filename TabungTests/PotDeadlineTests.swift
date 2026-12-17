import XCTest
@testable import Tabung

/// `MoneyCalculator.requiredMonthly` / `monthsUntil`: fixed dates and calendar.
final class PotDeadlineTests: XCTestCase {

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }

    private func d(_ s: String) -> Decimal { Decimal(string: s)! }

    private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day))!
    }

    func testWholeMonths() {
        XCTAssertEqual(MoneyCalculator.monthsUntil(date(2026, 12, 15), asOf: date(2026, 6, 15), calendar: calendar), 6)
    }

    func testPartMonthCountsAsFullMonth() {
        XCTAssertEqual(MoneyCalculator.monthsUntil(date(2026, 12, 20), asOf: date(2026, 6, 15), calendar: calendar), 7)
    }

    func testLessThanAMonthIsOneMonth() {
        XCTAssertEqual(MoneyCalculator.monthsUntil(date(2026, 6, 20), asOf: date(2026, 6, 15), calendar: calendar), 1)
    }

    func testTodayOrPastHasNoMonths() {
        XCTAssertNil(MoneyCalculator.monthsUntil(date(2026, 6, 15), asOf: date(2026, 6, 15), calendar: calendar))
        XCTAssertNil(MoneyCalculator.monthsUntil(date(2026, 1, 1), asOf: date(2026, 6, 15), calendar: calendar))
    }

    func testRequiredMonthlySplitsRemainingEvenly() {
        let amount = MoneyCalculator.requiredMonthly(
            remaining: d("6000"), deadline: date(2026, 12, 15), asOf: date(2026, 6, 15), calendar: calendar)
        XCTAssertEqual(amount, d("1000"))
    }

    func testRequiredMonthlyRoundsUpToTheSen() {
        let amount = MoneyCalculator.requiredMonthly(
            remaining: d("100"), deadline: date(2026, 9, 15), asOf: date(2026, 6, 15), calendar: calendar)
        XCTAssertEqual(amount, d("33.34"))
    }

    func testNothingRemainingOrPastDeadlineGivesNil() {
        XCTAssertNil(MoneyCalculator.requiredMonthly(
            remaining: 0, deadline: date(2026, 12, 15), asOf: date(2026, 6, 15), calendar: calendar))
        XCTAssertNil(MoneyCalculator.requiredMonthly(
            remaining: d("500"), deadline: date(2026, 1, 15), asOf: date(2026, 6, 15), calendar: calendar))
    }

    func testDaysUntil() {
        XCTAssertEqual(MoneyCalculator.daysUntil(date(2026, 6, 20), asOf: date(2026, 6, 15), calendar: calendar), 5)
        XCTAssertEqual(MoneyCalculator.daysUntil(date(2026, 7, 1), asOf: date(2026, 6, 30), calendar: calendar), 1)
    }

    func testDaysUntilNilWhenTodayOrPast() {
        XCTAssertNil(MoneyCalculator.daysUntil(date(2026, 6, 15), asOf: date(2026, 6, 15), calendar: calendar))
        XCTAssertNil(MoneyCalculator.daysUntil(date(2026, 6, 1), asOf: date(2026, 6, 15), calendar: calendar))
    }

    func testDaysLeftIfSoonOnlyWithinThirtyDays() {
        let now = date(2026, 6, 15)
        XCTAssertEqual(MoneyCalculator.daysLeftIfSoon(date(2026, 7, 15), asOf: now, calendar: calendar), 30)
        XCTAssertNil(MoneyCalculator.daysLeftIfSoon(date(2026, 7, 16), asOf: now, calendar: calendar))
        XCTAssertNil(MoneyCalculator.daysLeftIfSoon(date(2026, 6, 10), asOf: now, calendar: calendar))
    }
}
