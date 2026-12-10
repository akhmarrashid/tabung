import XCTest
@testable import Tabung

/// `MonthSummary.savingsRatePercent`: value types only.
final class SavingsRateTests: XCTestCase {

    private func d(_ s: String) -> Decimal { Decimal(string: s)! }

    private func summary(moneyIn: String, saved: String) -> MonthSummary {
        MonthSummary(month: Date(timeIntervalSince1970: 0), moneyIn: d(moneyIn), spent: 0, savedToPots: d(saved))
    }

    func testHalfSaved() {
        XCTAssertEqual(summary(moneyIn: "800", saved: "400").savingsRatePercent, 50)
    }

    func testRoundsToNearestPercent() {
        XCTAssertEqual(summary(moneyIn: "300", saved: "100").savingsRatePercent, 33)
        XCTAssertEqual(summary(moneyIn: "300", saved: "200").savingsRatePercent, 67)
    }

    func testNilWhenNothingCameIn() {
        XCTAssertNil(summary(moneyIn: "0", saved: "100").savingsRatePercent)
    }

    func testNilWhenNothingSaved() {
        XCTAssertNil(summary(moneyIn: "500", saved: "0").savingsRatePercent)
    }

    func testNilWhenMoreCameOutOfPotsThanWentIn() {
        XCTAssertNil(summary(moneyIn: "500", saved: "-50").savingsRatePercent)
    }

    func testCanPassOneHundredWhenEarlierMoneyWasMovedIn() {
        XCTAssertEqual(summary(moneyIn: "100", saved: "150").savingsRatePercent, 150)
    }
}
