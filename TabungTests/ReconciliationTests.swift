import XCTest
import SwiftData
@testable import Tabung

/// `MoneyCalculator.balanceAdjustment`: value types only.
final class BalanceAdjustmentTests: XCTestCase {

    private func d(_ s: String) -> Decimal { Decimal(string: s)! }

    func testBankHasMoreIsADeposit() {
        XCTAssertEqual(
            MoneyCalculator.balanceAdjustment(from: d("100"), to: d("112.35")),
            BalanceAdjustment(kind: .addMoney, amount: d("12.35"))
        )
    }

    func testBankHasLessIsASpend() {
        XCTAssertEqual(
            MoneyCalculator.balanceAdjustment(from: d("100"), to: d("99.99")),
            BalanceAdjustment(kind: .spend, amount: d("0.01"))
        )
    }

    func testMatchingBalancesNeedNothing() {
        XCTAssertNil(MoneyCalculator.balanceAdjustment(from: d("250.50"), to: d("250.50")))
    }
}

/// `AccountReconciling` against the demo data: balance RM 10,333.60,
/// Unallocated RM 4,633.60, Car RM 2,100, House RM 3,600.
@MainActor
final class AccountReconcilingTests: XCTestCase {

    private var container: ModelContainer!
    private var context: ModelContext { container.mainContext }

    override func setUp() async throws {
        container = try ModelContainer(
            for: Account.self, Pot.self, Transaction.self, Allocation.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        SeedData.insert(into: context)
        try context.save()
    }

    override func tearDown() async throws {
        container = nil
    }

    private func d(_ s: String) -> Decimal { Decimal(string: s)! }

    private var account: Account { try! context.fetch(FetchDescriptor<Account>()).first! }

    func testBankHasMoreAddsADepositToUnallocated() throws {
        let transaction = try AccountReconciling.match(account, bankBalance: d("10400"), in: context)

        XCTAssertEqual(transaction?.kind, .addMoney)
        XCTAssertEqual(transaction?.amount, d("66.40"))
        XCTAssertEqual(transaction?.note, AccountReconciling.note)
        XCTAssertEqual(account.balance, d("10400"))
        XCTAssertEqual(account.unallocated, d("4700"))
        XCTAssertEqual(account.totalInPots, d("5700"))
    }

    func testBankHasLessRecordsASpend() throws {
        let transaction = try AccountReconciling.match(account, bankBalance: d("10000"), in: context)

        XCTAssertEqual(transaction?.kind, .spend)
        XCTAssertEqual(transaction?.amount, d("333.60"))
        XCTAssertEqual(account.balance, d("10000"))
        XCTAssertEqual(account.unallocated, d("4300"))
    }

    func testMatchingBalanceChangesNothing() throws {
        let countBefore = account.transactions.count
        XCTAssertNil(try AccountReconciling.match(account, bankBalance: d("10333.60"), in: context))
        XCTAssertEqual(account.transactions.count, countBefore)
    }

    func testRefusesASpendBiggerThanUnallocated() {
        let countBefore = account.transactions.count
        // RM 5,333.60 less than Tabung, but only RM 4,633.60 is unallocated.
        XCTAssertThrowsError(try AccountReconciling.match(account, bankBalance: d("5000"), in: context))
        XCTAssertEqual(account.transactions.count, countBefore)
        XCTAssertEqual(account.balance, d("10333.60"))
    }

    func testCanSpendAllOfUnallocated() throws {
        try AccountReconciling.match(account, bankBalance: d("5700"), in: context)
        XCTAssertEqual(account.unallocated, 0)
        XCTAssertEqual(account.balance, d("5700"))
    }
}
