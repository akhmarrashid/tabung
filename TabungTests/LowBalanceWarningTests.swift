import XCTest
@testable import Tabung

/// `MoneyCalculator.isLowBalance` and the stored-threshold parsing.
final class LowBalanceWarningTests: XCTestCase {

    private func d(_ s: String) -> Decimal { Decimal(string: s)! }

    func testBelowThresholdIsLow() {
        XCTAssertTrue(MoneyCalculator.isLowBalance(unallocated: d("99.99"), threshold: d("100")))
    }

    func testAtThresholdIsNotLow() {
        XCTAssertFalse(MoneyCalculator.isLowBalance(unallocated: d("100"), threshold: d("100")))
    }

    func testAboveThresholdIsNotLow() {
        XCTAssertFalse(MoneyCalculator.isLowBalance(unallocated: d("250"), threshold: d("100")))
    }

    func testZeroThresholdTurnsWarningOff() {
        XCTAssertFalse(MoneyCalculator.isLowBalance(unallocated: 0, threshold: 0))
    }

    func testEmptyUnallocatedIsLowWhenWarningOn() {
        XCTAssertTrue(MoneyCalculator.isLowBalance(unallocated: 0, threshold: d("50")))
    }

    func testStoredThresholdParsing() {
        XCTAssertEqual(Money.lowBalanceThreshold(from: "150.50"), d("150.50"))
        XCTAssertNil(Money.lowBalanceThreshold(from: ""))
        XCTAssertNil(Money.lowBalanceThreshold(from: "0"))
        XCTAssertNil(Money.lowBalanceThreshold(from: "abc"))
    }
}
