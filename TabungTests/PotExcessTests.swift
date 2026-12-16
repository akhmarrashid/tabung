import XCTest
@testable import Tabung

/// `MoneyCalculator.excessAmount`: value types only.
final class PotExcessTests: XCTestCase {

    private func d(_ s: String) -> Decimal { Decimal(string: s)! }

    func testBelowTargetHasNoExcess() {
        XCTAssertEqual(MoneyCalculator.excessAmount(target: d("1000"), balance: d("400")), 0)
    }

    func testExactlyAtTargetHasNoExcess() {
        XCTAssertEqual(MoneyCalculator.excessAmount(target: d("1000"), balance: d("1000")), 0)
    }

    func testAboveTargetGivesTheDifference() {
        XCTAssertEqual(MoneyCalculator.excessAmount(target: d("1000"), balance: d("1250.50")), d("250.50"))
    }

    func testNoTargetHasNoExcess() {
        XCTAssertEqual(MoneyCalculator.excessAmount(target: 0, balance: d("500")), 0)
    }

    func testEmptyPotHasNoExcess() {
        XCTAssertEqual(MoneyCalculator.excessAmount(target: d("1000"), balance: 0), 0)
    }
}
