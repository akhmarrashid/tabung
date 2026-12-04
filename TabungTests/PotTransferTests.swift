import XCTest
import SwiftData
@testable import Tabung

/// `PotTransfer` against the demo data: Car RM 2,100, House RM 3,600,
/// Unallocated RM 4,633.60, account balance RM 10,333.60.
@MainActor
final class PotTransferTests: XCTestCase {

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

    func testMovesMoneyBetweenPotsWithoutTouchingUnallocated() throws {
        let countBefore = account.transactions.count
        try PotTransfer.move(d("500"), from: pot("House"), to: pot("Car"), in: context)

        XCTAssertEqual(pot("House").currentAmount, d("3100"))
        XCTAssertEqual(pot("Car").currentAmount, d("2600"))
        XCTAssertEqual(account.unallocated, d("4633.60"))
        XCTAssertEqual(account.balance, d("10333.60"))
        XCTAssertEqual(account.transactions.count, countBefore + 2)
    }

    func testBothHalvesShareTheNote() throws {
        try PotTransfer.move(d("10"), from: pot("House"), to: pot("Car"), in: context)
        let note = PotTransfer.defaultNote(from: pot("House"), to: pot("Car"))
        let halves = account.transactions.filter { $0.note == note }
        XCTAssertEqual(Set(halves.map(\.kind)), [.takeFromPot, .moveToPot])
    }

    func testRefusesMoreThanThePotHolds() {
        XCTAssertThrowsError(try PotTransfer.move(d("2100.01"), from: pot("Car"), to: pot("House"), in: context))
        XCTAssertEqual(pot("Car").currentAmount, d("2100"))
    }

    func testRefusesSamePotAndZeroAmount() {
        XCTAssertThrowsError(try PotTransfer.move(d("10"), from: pot("Car"), to: pot("Car"), in: context))
        XCTAssertThrowsError(try PotTransfer.move(0, from: pot("Car"), to: pot("House"), in: context))
    }
}
