import XCTest
import SwiftData
@testable import Tabung

/// `PotRestoring` against the demo data: Car RM 2,100, House RM 3,600.
@MainActor
final class PotRestoringTests: XCTestCase {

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

    func testRestoredPotIsActiveAgainAtZero() throws {
        let car = pot("Car")
        try PotDeletion.delete(car, in: context)
        try PotRestoring.restore(car, in: context)

        XCTAssertFalse(car.isArchived)
        XCTAssertEqual(car.currentAmount, 0, "the money stayed in Unallocated")
        XCTAssertEqual(account.unallocated, d("6733.60"))
        XCTAssertEqual(account.balance, d("10333.60"))
        XCTAssertEqual(Set(account.activePots.map(\.name)), ["Car", "House"])
    }

    func testRestoredPotGoesToTheEnd() throws {
        let car = pot("Car")
        let house = pot("House")
        PotOrdering.move(in: account, from: IndexSet(integer: 1), to: 0, context: context)
        XCTAssertEqual(account.activePots.map(\.name), ["House", "Car"])

        try PotDeletion.delete(house, in: context)
        try PotRestoring.restore(house, in: context)
        XCTAssertEqual(account.activePots.map(\.name), ["Car", "House"])
        XCTAssertGreaterThan(house.sortOrder, car.sortOrder)
    }

    func testRestoringAnActivePotChangesNothing() throws {
        let car = pot("Car")
        let before = car.sortOrder
        try PotRestoring.restore(car, in: context)
        XCTAssertFalse(car.isArchived)
        XCTAssertEqual(car.sortOrder, before)
    }

    func testRestoredPotCanBeDeletedAgain() throws {
        let car = pot("Car")
        try PotDeletion.delete(car, in: context)
        try PotRestoring.restore(car, in: context)
        try PotDeletion.delete(car, in: context)
        XCTAssertTrue(car.isArchived)
        XCTAssertEqual(account.balance, d("10333.60"))
    }
}
