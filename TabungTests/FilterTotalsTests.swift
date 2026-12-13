import XCTest
@testable import Tabung

/// `MoneyCalculator.filterTotals`: value types only, no SwiftData.
final class FilterTotalsTests: XCTestCase {

    private func d(_ s: String) -> Decimal { Decimal(string: s)! }

    private func tx(_ kind: TransactionKind, _ amount: String) -> TransactionSnapshot {
        TransactionSnapshot(
            id: UUID(), kind: kind, amount: d(amount), date: .now, note: "",
            relatedPotId: nil, allocations: []
        )
    }

    func testEmptyListIsAllZero() {
        let totals = MoneyCalculator.filterTotals([])
        XCTAssertEqual(totals, FilterTotals(count: 0, moneyIn: 0, spent: 0))
    }

    func testSumsDepositsAndSpending() {
        let totals = MoneyCalculator.filterTotals([
            tx(.addMoney, "8000"),
            tx(.addMoney, "1200.50"),
            tx(.spend, "120.25"),
            tx(.spend, "4"),
        ])
        XCTAssertEqual(totals.count, 4)
        XCTAssertEqual(totals.moneyIn, d("9200.50"))
        XCTAssertEqual(totals.spent, d("124.25"))
    }

    func testPotMovesCountButAddNoMoney() {
        let totals = MoneyCalculator.filterTotals([
            tx(.takeFromPot, "300"),
            tx(.moveToPot, "500"),
            tx(.spend, "10"),
        ])
        XCTAssertEqual(totals.count, 3)
        XCTAssertEqual(totals.moneyIn, 0)
        XCTAssertEqual(totals.spent, 10)
    }
}
