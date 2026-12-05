import XCTest
import SwiftData
@testable import Tabung

/// Which form "Repeat" opens, and when it's offered, against the demo data.
@MainActor
final class RepeatTransactionTests: XCTestCase {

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

    private var account: Account { try! context.fetch(FetchDescriptor<Account>()).first! }
    private func transaction(_ note: String) -> Transaction { account.transactions.first { $0.note == note }! }

    func testRepeatOpensTheMatchingForm() {
        XCTAssertEqual(EntryKind(repeating: transaction("Salary")), .addMoney)
        XCTAssertEqual(EntryKind(repeating: transaction("Grab refund")), .addUnallocated)
        XCTAssertEqual(EntryKind(repeating: transaction("Groceries")), .spend)
        XCTAssertEqual(EntryKind(repeating: transaction("Car service")), .takeFromPot)
    }

    func testEverythingInTheDemoDataCanBeRepeated() {
        XCTAssertTrue(account.transactions.allSatisfy(EntryKind.canRepeat))
    }

    func testMovesForADeletedPotCanNotBeRepeated() throws {
        let car = account.pots.first { $0.name == "Car" }!
        try PotDeletion.delete(car, in: context)

        XCTAssertFalse(EntryKind.canRepeat(transaction("Car service")))
        XCTAssertFalse(EntryKind.canRepeat(transaction(PotDeletion.closingNote(for: car))))
        // A deposit that was partly split to Car can still be repeated;
        // the deleted pot is just left out of the split.
        XCTAssertTrue(EntryKind.canRepeat(transaction("Salary")))
    }
}
