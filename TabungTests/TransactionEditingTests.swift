import XCTest
import SwiftData
@testable import Tabung

/// `TransactionEditing` against a real (in-memory) SwiftData store seeded
/// with the demo data.
@MainActor
final class TransactionEditingTests: XCTestCase {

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
    private func pot(_ name: String) -> Pot { account.pots.first { $0.name == name }! }
    private func transaction(_ note: String) -> Transaction {
        account.transactions.first { $0.note == note }!
    }

    func testDeleteSalary() throws {
        try TransactionEditing.delete(transaction("Salary"), in: context)

        XCTAssertEqual(account.transactions.count, 6)
        XCTAssertEqual(pot("Car").currentAmount, d("100"))
        XCTAssertEqual(pot("House").currentAmount, d("1600"))
        XCTAssertEqual(account.unallocated, d("633.60"))
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Allocation>()), 3,
                       "the salary's two allocations should be deleted with it")
    }

    func testEditCarServiceToEmptyPot() throws {
        try TransactionEditing.update(
            transaction("Car service"), amount: d("2400"), date: .now, note: "Car service",
            pot: pot("Car"), allocations: [], in: context
        )
        XCTAssertEqual(pot("Car").currentAmount, 0)
    }

    func testEditCarServicePastZeroIsRefusedAndNothingChanges() {
        XCTAssertThrowsError(
            try TransactionEditing.update(
                transaction("Car service"), amount: d("2500"), date: .now, note: "Changed",
                pot: pot("Car"), allocations: [], in: context
            )
        ) { error in
            XCTAssertEqual((error as? TransactionEditError)?.message,
                           "This change would leave Car at \(Money.format(d("-100")))."
            )
        }
        XCTAssertEqual(transaction("Car service").amount, d("300"))
        XCTAssertEqual(pot("Car").currentAmount, d("2100"))
    }

    /// Checklist steps run in order: once "Car service" takes RM 2,400 out of
    /// Car, the Salary's RM 2,000 is what that withdrawal relies on.
    func testDeleteSalaryAfterEmptyingCarIsRefused() throws {
        try TransactionEditing.update(
            transaction("Car service"), amount: d("2400"), date: .now, note: "Car service",
            pot: pot("Car"), allocations: [], in: context
        )
        XCTAssertThrowsError(try TransactionEditing.delete(transaction("Salary"), in: context)) { error in
            XCTAssertEqual((error as? TransactionEditError)?.message,
                           "Deleting this transaction would leave Car at \(Money.format(d("-2000")))."
            )
        }
        XCTAssertEqual(account.transactions.count, 7)
    }

    func testEditSalarySplitReplacesAllocations() throws {
        try TransactionEditing.update(
            transaction("Salary"), amount: d("8000"), date: .now, note: "Salary",
            pot: nil, allocations: [(pot("Car"), d("1000")), (pot("House"), d("3000"))],
            in: context
        )
        XCTAssertEqual(transaction("Salary").allocations.count, 2)
        XCTAssertEqual(pot("Car").currentAmount, d("1100"))
        XCTAssertEqual(pot("House").currentAmount, d("4600"))
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Allocation>()), 5,
                       "old allocations must not be left orphaned")
    }

    func testSplitLargerThanDepositIsRefused() {
        XCTAssertThrowsError(
            try TransactionEditing.update(
                transaction("Freelance project"), amount: d("800"), date: .now, note: "",
                pot: nil, allocations: [(pot("Car"), d("900"))], in: context
            )
        )
    }
}
