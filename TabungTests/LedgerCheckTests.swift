import XCTest
@testable import Tabung

/// `MoneyCalculator.ledgerIssues`: value types only.
final class LedgerCheckTests: XCTestCase {

    private func d(_ s: String) -> Decimal { Decimal(string: s)! }

    private let car = UUID()
    private let house = UUID()

    private func pot(_ id: UUID) -> PotSnapshot {
        PotSnapshot(id: id, targetAmount: 1000, colorHex: "#FF9500")
    }

    private func tx(
        _ kind: TransactionKind,
        _ amount: String,
        pot: UUID? = nil,
        allocations: [(UUID, String)] = []
    ) -> TransactionSnapshot {
        TransactionSnapshot(
            id: UUID(),
            kind: kind,
            amount: d(amount),
            date: Date(timeIntervalSince1970: 0),
            note: "",
            relatedPotId: pot,
            allocations: allocations.map { AllocationItem(potId: $0.0, amount: d($0.1)) }
        )
    }

    private func account(_ transactions: [TransactionSnapshot], initial: String = "0") -> AccountSnapshot {
        AccountSnapshot(id: UUID(), initialBalance: d(initial), pots: [pot(car), pot(house)], transactions: transactions)
    }

    func testSoundAccountHasNoIssues() {
        let books = account([
            tx(.addMoney, "500", allocations: [(car, "200"), (house, "100")]),
            tx(.spend, "50"),
            tx(.moveToPot, "25", pot: car),
            tx(.takeFromPot, "10", pot: car)
        ])
        XCTAssertEqual(MoneyCalculator.ledgerIssues(books), [])
    }

    func testEmptyAccountHasNoIssues() {
        XCTAssertEqual(MoneyCalculator.ledgerIssues(account([])), [])
    }

    func testNegativeUnallocatedIsReported() {
        let books = account([tx(.spend, "40")])
        XCTAssertEqual(
            MoneyCalculator.ledgerIssues(books),
            [.negativeBalance(.unallocated(balance: d("-40")))]
        )
    }

    func testNegativePotIsReported() {
        let books = account([
            tx(.addMoney, "100"),
            tx(.takeFromPot, "30", pot: car)
        ])
        XCTAssertEqual(
            MoneyCalculator.ledgerIssues(books),
            [.negativeBalance(.pot(id: car, balance: d("-30")))]
        )
    }

    func testZeroAmountIsReported() {
        let t = tx(.spend, "0")
        XCTAssertEqual(
            MoneyCalculator.ledgerIssues(account([t], initial: "10")),
            [.nonPositiveAmount(transactionID: t.id)]
        )
    }

    func testAllocatingMoreThanTheDepositIsReported() {
        let t = tx(.addMoney, "100", allocations: [(car, "80"), (house, "40")])
        let issues = MoneyCalculator.ledgerIssues(account([t]))
        XCTAssertTrue(issues.contains(
            .allocationsExceedDeposit(transactionID: t.id, deposit: d("100"), allocated: d("120"))
        ))
    }

    func testNonPositiveAllocationIsReported() {
        let t = tx(.addMoney, "100", allocations: [(car, "0")])
        XCTAssertEqual(
            MoneyCalculator.ledgerIssues(account([t])),
            [.nonPositiveAllocation(transactionID: t.id)]
        )
    }

    func testTransferWithoutAPotIsReported() {
        let t = tx(.moveToPot, "10")
        let issues = MoneyCalculator.ledgerIssues(account([tx(.addMoney, "50"), t]))
        XCTAssertEqual(issues, [.unknownPot(transactionID: t.id)])
    }

    func testTransferToAPotOutsideTheAccountIsReported() {
        let t = tx(.moveToPot, "10", pot: UUID())
        let issues = MoneyCalculator.ledgerIssues(account([tx(.addMoney, "50"), t]))
        XCTAssertEqual(issues, [.unknownPot(transactionID: t.id)])
    }

    func testAllocationToAPotOutsideTheAccountIsReported() {
        let t = tx(.addMoney, "50", allocations: [(UUID(), "10")])
        XCTAssertEqual(
            MoneyCalculator.ledgerIssues(account([t])),
            [.unknownPot(transactionID: t.id)]
        )
    }
}
