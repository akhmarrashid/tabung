import XCTest
import SwiftData
@testable import Tabung

/// `PotSpending` against the demo data: Car RM 2,100, House RM 3,600,
/// Unallocated RM 4,633.60, account balance RM 10,333.60.
@MainActor
final class PotSpendingTests: XCTestCase {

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

    func testSpendsFromThePotAndLeavesUnallocatedAlone() throws {
        let countBefore = account.transactions.count
        try PotSpending.spend(d("350.50"), from: pot("Car"), note: "Road tax", in: context)

        XCTAssertEqual(pot("Car").currentAmount, d("1749.50"))
        XCTAssertEqual(pot("House").currentAmount, d("3600"))
        XCTAssertEqual(account.unallocated, d("4633.60"))
        XCTAssertEqual(account.balance, d("9983.10"))
        XCTAssertEqual(account.transactions.count, countBefore + 2)

        let halves = account.transactions.filter { $0.note == "Road tax" }
        XCTAssertEqual(Set(halves.map(\.kind)), [.takeFromPot, .spend])
        XCTAssertTrue(halves.allSatisfy { $0.amount == d("350.50") })
    }

    func testEmptyNoteUsesTheDefault() throws {
        try PotSpending.spend(d("10"), from: pot("House"), note: "  ", in: context)
        let note = PotSpending.defaultNote(for: pot("House"))
        XCTAssertEqual(account.transactions.filter { $0.note == note }.count, 2)
    }

    func testCanSpendEverythingInThePot() throws {
        try PotSpending.spend(d("2100"), from: pot("Car"), in: context)
        XCTAssertEqual(pot("Car").currentAmount, 0)
    }

    func testRefusesMoreThanThePotHolds() {
        let countBefore = account.transactions.count
        XCTAssertThrowsError(try PotSpending.spend(d("2100.01"), from: pot("Car"), in: context))
        XCTAssertEqual(pot("Car").currentAmount, d("2100"))
        XCTAssertEqual(account.transactions.count, countBefore)
    }

    func testRefusesZeroAndDeletedPots() throws {
        XCTAssertThrowsError(try PotSpending.spend(0, from: pot("Car"), in: context))

        let car = pot("Car")
        try PotDeletion.delete(car, in: context)
        XCTAssertThrowsError(try PotSpending.spend(d("1"), from: car, in: context))
    }
}
