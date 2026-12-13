import XCTest
@testable import Tabung

final class SpendingBudgetTests: XCTestCase {

    private func d(_ s: String) -> Decimal { Decimal(string: s)! }

    func testNoBudgetGivesNoUsage() {
        XCTAssertNil(MoneyCalculator.budgetUsage(spent: d("50"), budget: 0))
        XCTAssertNil(MoneyCalculator.budgetUsage(spent: d("50"), budget: d("-10")))
    }

    func testUnderBudget() throws {
        let usage = try XCTUnwrap(MoneyCalculator.budgetUsage(spent: d("250"), budget: d("1000")))
        XCTAssertEqual(usage.remaining, d("750"))
        XCTAssertEqual(usage.fraction, 0.25, accuracy: 0.0001)
        XCTAssertFalse(usage.isOver)
    }

    func testExactlyOnBudgetIsNotOver() throws {
        let usage = try XCTUnwrap(MoneyCalculator.budgetUsage(spent: d("1000"), budget: d("1000")))
        XCTAssertEqual(usage.remaining, 0)
        XCTAssertEqual(usage.fraction, 1, accuracy: 0.0001)
        XCTAssertFalse(usage.isOver)
    }

    func testOverBudgetCapsFractionAndGoesNegative() throws {
        let usage = try XCTUnwrap(MoneyCalculator.budgetUsage(spent: d("1500.50"), budget: d("1000")))
        XCTAssertEqual(usage.remaining, d("-500.50"))
        XCTAssertEqual(usage.fraction, 1, accuracy: 0.0001)
        XCTAssertTrue(usage.isOver)
    }

    func testNothingSpent() throws {
        let usage = try XCTUnwrap(MoneyCalculator.budgetUsage(spent: 0, budget: d("1000")))
        XCTAssertEqual(usage.fraction, 0)
        XCTAssertEqual(usage.remaining, d("1000"))
    }
}

final class DailyAllowanceTests: XCTestCase {

    private func d(_ s: String) -> Decimal { Decimal(string: s)! }
    private var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }
    private func date(_ y: Int, _ m: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: day, hour: 12))!
    }

    func testSplitsRemainingOverDaysLeftIncludingToday() throws {
        // 31-day month, on the 22nd: 10 days left (22...31).
        let usage = try XCTUnwrap(MoneyCalculator.budgetUsage(spent: d("300"), budget: d("1000")))
        let a = try XCTUnwrap(usage.dailyAllowance(forMonthOf: date(2026, 12, 1), asOf: date(2026, 12, 22), calendar: calendar))
        XCTAssertEqual(a.daysLeft, 10)
        XCTAssertEqual(a.perDay, d("70"))
    }

    func testRoundsDownToTheCent() throws {
        let usage = try XCTUnwrap(MoneyCalculator.budgetUsage(spent: 0, budget: d("100")))
        let a = try XCTUnwrap(usage.dailyAllowance(forMonthOf: date(2026, 12, 1), asOf: date(2026, 12, 29), calendar: calendar))
        XCTAssertEqual(a.daysLeft, 3)
        XCTAssertEqual(a.perDay, d("33.33"))
    }

    func testLastDayOfMonth() throws {
        let usage = try XCTUnwrap(MoneyCalculator.budgetUsage(spent: d("900"), budget: d("1000")))
        let a = try XCTUnwrap(usage.dailyAllowance(forMonthOf: date(2026, 12, 1), asOf: date(2026, 12, 31), calendar: calendar))
        XCTAssertEqual(a.daysLeft, 1)
        XCTAssertEqual(a.perDay, d("100"))
    }

    func testNilWhenOverOrExactlyOnBudget() throws {
        let over = try XCTUnwrap(MoneyCalculator.budgetUsage(spent: d("1200"), budget: d("1000")))
        XCTAssertNil(over.dailyAllowance(forMonthOf: date(2026, 12, 1), asOf: date(2026, 12, 10), calendar: calendar))
        let exact = try XCTUnwrap(MoneyCalculator.budgetUsage(spent: d("1000"), budget: d("1000")))
        XCTAssertNil(exact.dailyAllowance(forMonthOf: date(2026, 12, 1), asOf: date(2026, 12, 10), calendar: calendar))
    }

    func testNilForPastMonth() throws {
        let usage = try XCTUnwrap(MoneyCalculator.budgetUsage(spent: d("300"), budget: d("1000")))
        XCTAssertNil(usage.dailyAllowance(forMonthOf: date(2026, 11, 1), asOf: date(2026, 12, 10), calendar: calendar))
    }
}
