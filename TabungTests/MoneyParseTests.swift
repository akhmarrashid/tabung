import XCTest
@testable import Tabung

/// `Money.parse`: strict reading of typed amounts.
final class MoneyParseTests: XCTestCase {
    private func d(_ s: String) -> Decimal { Decimal(string: s)! }

    func testAcceptsPlainAndFormattedAmounts() {
        XCTAssertEqual(Money.parse("400"), d("400"))
        XCTAssertEqual(Money.parse("400.5"), d("400.5"))
        XCTAssertEqual(Money.parse("RM 1,234.56"), d("1234.56"))
        XCTAssertEqual(Money.parse(".5"), d("0.5"))
        XCTAssertEqual(Money.parse("5."), d("5"))
        XCTAssertEqual(Money.parse("-20.00"), d("-20"))
    }

    func testRejectsMoreThanTwoDecimals() {
        XCTAssertNil(Money.parse("12.345"))
    }

    func testRejectsJunk() {
        XCTAssertNil(Money.parse(""))
        XCTAssertNil(Money.parse("."))
        XCTAssertNil(Money.parse("-"))
        XCTAssertNil(Money.parse("5abc"))
        XCTAssertNil(Money.parse("1e3"))
        XCTAssertNil(Money.parse("1.2.3"))
        XCTAssertNil(Money.parse("--5"))
        XCTAssertNil(Money.parse("+5"))
    }
}
