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
