import XCTest
@testable import Tabung

/// `Money.display`: the mask used when balances are hidden.
final class MoneyDisplayTests: XCTestCase {
    func testShowsAmountWhenNotHidden() {
        XCTAssertEqual(Money.display(Decimal(string: "400")!, hidden: false), Money.format(Decimal(string: "400")!))
    }

    func testMasksAmountWhenHidden() {
        XCTAssertEqual(Money.display(Decimal(string: "400")!, hidden: true), "RM ••••")
        XCTAssertFalse(Money.display(Decimal(string: "400")!, hidden: true).contains("400"))
    }
}
