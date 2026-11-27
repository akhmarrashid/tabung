import XCTest
import SwiftData
@testable import Tabung

/// `PotDeletion` against the demo data: Car RM 2,100, House RM 3,600,
/// Unallocated RM 4,633.60, account balance RM 10,333.60.
@MainActor
final class PotDeletionTests: XCTestCase {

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

    func testDeletingPotWithMoneyMovesItToUnallocated() throws {
        let car = pot("Car")
        try PotDeletion.delete(car, in: context)

        XCTAssertEqual(account.balance, d("10333.60"), "the cash never leaves the account")
        XCTAssertEqual(account.unallocated, d("6733.60"))
        XCTAssertEqual(car.currentAmount, 0)
        XCTAssertTrue(car.isArchived)
        XCTAssertEqual(account.activePots.map(\.name), ["House"])

        let closing = transaction(PotDeletion.closingNote(for: car))
        XCTAssertEqual(closing.kind, .takeFromPot)
        XCTAssertEqual(closing.amount, d("2100"))
        XCTAssertEqual(closing.relatedPot?.id, car.id)
    }

    func testHistoryStillNamesDeletedPot() throws {
        try PotDeletion.delete(pot("Car"), in: context)

        XCTAssertEqual(transaction("Car service").relatedPot?.name, "Car")
        XCTAssertEqual(transaction("Salary").allocations.count, 2,
                       "past deposits keep their split into the deleted pot")
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Allocation>()), 5)
    }

    func testPotWithoutHistoryIsRemoved() throws {
        let holiday = Pot(name: "Holiday", targetAmount: d("3000"))
        holiday.account = account
        context.insert(holiday)
        try context.save()

        try PotDeletion.delete(holiday, in: context)

        XCTAssertNil(account.pots.first { $0.name == "Holiday" })
        XCTAssertEqual(account.transactions.count, 7, "no closing transaction for an empty pot")
    }

    func testEditThatRefillsDeletedPotIsRefused() throws {
        try PotDeletion.delete(pot("Car"), in: context)

        XCTAssertThrowsError(
            try TransactionEditing.delete(transaction(PotDeletion.closingNote(for: pot("Car"))), in: context)
        ) { error in
            XCTAssertEqual((error as? TransactionEditError)?.message,
                           "Deleting this transaction would change the balance of Car, which has been deleted.")
        }
        XCTAssertThrowsError(
            try TransactionEditing.update(
                transaction("Car service"), amount: d("200"), date: .now, note: "Car service",
                pot: pot("Car"), allocations: [], in: context
            )
        )
        XCTAssertEqual(pot("Car").currentAmount, 0)
    }

    func testUnrelatedEditsStillWorkAfterDeletingPot() throws {
        try PotDeletion.delete(pot("Car"), in: context)

        try TransactionEditing.update(
            transaction("Groceries"), amount: d("150"), date: .now, note: "Groceries",
            pot: nil, allocations: [], in: context
        )
        XCTAssertEqual(account.unallocated, d("6704.10"))
    }
}
