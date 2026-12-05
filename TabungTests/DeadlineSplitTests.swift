import XCTest
@testable import Tabung

/// `MoneyCalculator.deadlineSplit`: value types only.
final class DeadlineSplitTests: XCTestCase {

    private let car = UUID()
    private let house = UUID()
    private let trip = UUID()

    private func d(_ s: String) -> Decimal { Decimal(string: s)! }

    private func item(_ pot: UUID, _ amount: String) -> AllocationItem {
        AllocationItem(potId: pot, amount: d(amount))
    }

    func testEveryPotGetsItsNeedWhenTheDepositCoversThem() {
        let needs = [item(car, "300"), item(house, "500")]
        XCTAssertEqual(MoneyCalculator.deadlineSplit(needs: needs, for: d("1000")), needs)
    }

    func testEarlierPotsAreServedFirstWhenMoneyRunsOut() {
        let needs = [item(car, "300"), item(house, "500"), item(trip, "100")]
        let split = MoneyCalculator.deadlineSplit(needs: needs, for: d("400"))
        XCTAssertEqual(split, [item(car, "300"), item(house, "100")])
    }

    func testNeverAllocatesMoreThanTheDeposit() {
        let needs = [item(car, "300.55"), item(house, "500.45")]
        let split = MoneyCalculator.deadlineSplit(needs: needs, for: d("600"))
        XCTAssertEqual(split.reduce(Decimal.zero) { $0 + $1.amount }, d("600"))
    }

    func testSkipsPotsWithNoNeed() {
        let needs = [item(car, "0"), item(house, "200")]
        XCTAssertEqual(MoneyCalculator.deadlineSplit(needs: needs, for: d("1000")), [item(house, "200")])
    }

    func testNothingForAZeroDepositOrNoNeeds() {
        XCTAssertTrue(MoneyCalculator.deadlineSplit(needs: [item(car, "100")], for: 0).isEmpty)
        XCTAssertTrue(MoneyCalculator.deadlineSplit(needs: [], for: d("100")).isEmpty)
    }
}
