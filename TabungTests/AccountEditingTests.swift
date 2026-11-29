import XCTest
import SwiftData
@testable import Tabung

/// `AccountEditing` against the demo data: starting balance RM 0.00,
/// Car RM 2,100, House RM 3,600, Unallocated RM 4,633.60.
@MainActor
final class AccountEditingTests: XCTestCase {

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

    private func update(name: String? = nil, initialBalance: Decimal) throws {
        let account = account
        try AccountEditing.update(
            account,
            name: name ?? account.name,
            bankName: account.bankName,
            icon: account.icon,
            colorHex: account.colorHex,
            initialBalance: initialBalance,
            in: context
        )
    }

    func testEditingDetailsKeepsBalances() throws {
        try AccountEditing.update(
            account, name: "  Daily  ", bankName: "CIMB", icon: "wallet.pass.fill",
            colorHex: "#34C759", initialBalance: account.initialBalance, in: context
        )

        XCTAssertEqual(account.name, "Daily", "name is trimmed")
        XCTAssertEqual(account.bankName, "CIMB")
        XCTAssertEqual(account.icon, "wallet.pass.fill")
        XCTAssertEqual(account.colorHex, "#34C759")
        XCTAssertEqual(account.balance, d("10333.60"))
        XCTAssertEqual(account.unallocated, d("4633.60"))
    }

    func testRaisingStartingBalanceGrowsUnallocatedOnly() throws {
        try update(initialBalance: d("1000"))

        XCTAssertEqual(account.balance, d("11333.60"))
        XCTAssertEqual(account.unallocated, d("5633.60"))
        XCTAssertEqual(account.totalInPots, d("5700"), "pots never change with the starting balance")
    }

    func testLoweringStartingBalanceToExactlyEmptyUnallocatedIsAllowed() throws {
        try update(initialBalance: d("-4633.60"))
        XCTAssertEqual(account.unallocated, 0)
    }

    func testLoweringStartingBalanceBelowWhatIsInPotsIsRefused() throws {
        let tooLow = d("-4633.61")
        XCTAssertThrowsError(try update(initialBalance: tooLow)) { error in
            XCTAssertEqual(
                (error as? TransactionEditError)?.message,
                "A starting balance of \(Money.format(tooLow)) would leave Unallocated at \(Money.format(d("-0.01")))."
            )
        }
        XCTAssertEqual(account.initialBalance, 0, "nothing is written when refused")
        XCTAssertEqual(account.unallocated, d("4633.60"))
    }

    func testEmptyNameIsRefused() throws {
        let original = account.name
        XCTAssertThrowsError(try update(name: "   ", initialBalance: 0))
        XCTAssertEqual(account.name, original)
    }

    func testDeletingAccountRemovesPotsAndTransactions() throws {
        try AccountEditing.delete(account, in: context)

        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Account>()), 0)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Pot>()), 0)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Transaction>()), 0)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Allocation>()), 0)
    }

    func testDeletingOneAccountLeavesOthersAlone() throws {
        let other = Account(name: "Wallet", initialBalance: d("50"))
        context.insert(other)
        try context.save()

        let seeded = try context.fetch(FetchDescriptor<Account>()).first { $0.name != "Wallet" }!
        try AccountEditing.delete(seeded, in: context)

        let remaining = try context.fetch(FetchDescriptor<Account>())
        XCTAssertEqual(remaining.map(\.name), ["Wallet"])
        XCTAssertEqual(remaining.first?.balance, d("50"))
    }
}
