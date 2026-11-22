import XCTest
@testable import Tabung

/// Domain-only tests: plain value types, no SwiftData.
/// The fixture mirrors `SeedData` (Car + House in one Maybank account).
final class MoneyCalculatorTests: XCTestCase {

    private let car = UUID()
    private let house = UUID()
    private let salary = UUID()
    private let carService = UUID()
    private let groceries = UUID()
    private let refund = UUID()

    private func d(_ s: String) -> Decimal { Decimal(string: s)! }

    private func tx(
        _ kind: TransactionKind,
        _ amount: String,
        id: UUID = UUID(),
        pot: UUID? = nil,
        split: [(UUID, String)] = []
    ) -> TransactionSnapshot {
        TransactionSnapshot(
            id: id, kind: kind, amount: d(amount), date: .now, note: "",
            relatedPotId: pot,
            allocations: split.map { AllocationItem(potId: $0.0, amount: d($0.1)) }
        )
    }

    private var seed: AccountSnapshot {
        AccountSnapshot(
            id: UUID(),
            initialBalance: 0,
            pots: [
                PotSnapshot(id: car, targetAmount: d("50000"), colorHex: "#FF9500"),
                PotSnapshot(id: house, targetAmount: d("200000"), colorHex: "#00A896")
            ],
            transactions: [
                tx(.addMoney, "8000", id: salary, split: [(car, "2000"), (house, "2000")]),
                tx(.addMoney, "500", id: refund),
                tx(.spend, "120.50", id: groceries),
                tx(.addMoney, "800", split: [(car, "400"), (house, "400")]),
                tx(.takeFromPot, "300", id: carService, pot: car),
                tx(.addMoney, "1200", split: [(house, "1200")]),
                tx(.spend, "45.90")
            ]
        )
    }

    private func potBalance(_ pot: UUID, _ account: AccountSnapshot) -> Decimal {
        MoneyCalculator.potBalance(potId: pot, transactions: account.transactions)
    }

    // MARK: - Fixture sanity

    func testSeedBalances() {
        XCTAssertEqual(potBalance(car, seed), d("2100"))
        XCTAssertEqual(potBalance(house, seed), d("3600"))
        XCTAssertEqual(MoneyCalculator.accountBalance(seed), d("10333.60"))
        XCTAssertEqual(MoneyCalculator.unallocatedBalance(seed), d("4633.60"))
        XCTAssertEqual(MoneyCalculator.violations(seed), [])
    }

    // MARK: - removing / replacing

    func testRemovingSalary() {
        let after = seed.removing(transactionID: salary)
        XCTAssertEqual(after.transactions.count, seed.transactions.count - 1)
        XCTAssertEqual(potBalance(car, after), d("100"))
        XCTAssertEqual(potBalance(house, after), d("1600"))
        XCTAssertEqual(MoneyCalculator.unallocatedBalance(after), d("633.60"))
        XCTAssertEqual(MoneyCalculator.newViolations(from: seed, to: after), [])
    }

    func testRemovingUnknownIDChangesNothing() {
        XCTAssertEqual(seed.removing(transactionID: UUID()).transactions.count, seed.transactions.count)
    }

    func testReplacingKeepsCountAndSwapsValues() {
        let after = seed.replacing(tx(.takeFromPot, "2400", id: carService, pot: car))
        XCTAssertEqual(after.transactions.count, seed.transactions.count)
        XCTAssertEqual(potBalance(car, after), 0)
    }

    func testReplacingUnknownIDAppends() {
        let after = seed.replacing(tx(.spend, "10"))
        XCTAssertEqual(after.transactions.count, seed.transactions.count + 1)
    }

    // MARK: - violations

    /// Editing "Car service" up to the full pot is fine — the original RM300
    /// must not be double-counted against the new amount.
    func testEditTakeFromPotToExactlyEmptyIsAllowed() {
        let after = seed.replacing(tx(.takeFromPot, "2400", id: carService, pot: car))
        XCTAssertEqual(MoneyCalculator.newViolations(from: seed, to: after), [])
    }

    func testEditTakeFromPotPastZeroIsBlocked() {
        let after = seed.replacing(tx(.takeFromPot, "2500", id: carService, pot: car))
        XCTAssertEqual(
            MoneyCalculator.newViolations(from: seed, to: after),
            [.pot(id: car, balance: d("-100"))]
        )
    }

    func testDeletingDepositThatSpendingReliedOnIsBlocked() {
        // Groceries grows to RM 4,600: Unallocated is RM 154.10, still fine…
        let bigSpend = seed.replacing(tx(.spend, "4600", id: groceries))
        XCTAssertEqual(MoneyCalculator.violations(bigSpend), [])

        // …but deleting the RM 500 refund it relied on leaves it negative.
        let after = bigSpend.removing(transactionID: refund)
        XCTAssertEqual(
            MoneyCalculator.newViolations(from: bigSpend, to: after),
            [.unallocated(balance: d("-345.90"))]
        )
    }

    func testAlreadyNegativeBucketDoesNotBlockUnrelatedEdits() {
        // Overspend Unallocated first (e.g. data saved before the Spend form checked it).
        let broken = seed.replacing(tx(.spend, "5000", id: groceries))
        XCTAssertEqual(MoneyCalculator.violations(broken), [.unallocated(balance: d("-245.90"))])

        // Editing just the note/date of another transaction is allowed…
        let unrelated = broken.replacing(tx(.takeFromPot, "300", id: carService, pot: car))
        XCTAssertEqual(MoneyCalculator.newViolations(from: broken, to: unrelated), [])

        // …so is one that improves it, even if it's still negative…
        let better = broken.replacing(tx(.spend, "4900", id: groceries))
        XCTAssertEqual(MoneyCalculator.newViolations(from: broken, to: better), [])

        // …but making it worse is still blocked.
        let worse = broken.replacing(tx(.spend, "5001", id: groceries))
        XCTAssertEqual(
            MoneyCalculator.newViolations(from: broken, to: worse),
            [.unallocated(balance: d("-246.90"))]
        )
    }
}
