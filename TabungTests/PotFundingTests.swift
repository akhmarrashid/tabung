import XCTest
import SwiftData
@testable import Tabung

/// `PotFunding` against the demo data (Unallocated RM 4,633.60).
@MainActor
final class PotFundingTests: XCTestCase {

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

    override func tearDown() async throws { container = nil }

    private var account: Account { try! context.fetch(FetchDescriptor<Account>()).first! }

    private func setDeadlines() {
        for pot in account.activePots {
            pot.targetDate = Calendar.current.date(byAdding: .month, value: 10, to: .now)
        }
        try? context.save()
    }

    func testNothingToFundWithoutDeadlines() {
        for pot in account.activePots { pot.targetDate = nil }
        XCTAssertTrue(PotFunding.plan(for: account).isEmpty)
        XCTAssertThrowsError(try PotFunding.fund(account, in: context))
    }

    func testFundingMovesMoneyIntoPotsAndKeepsBalance() throws {
        setDeadlines()
        let balance = account.balance
        let unallocatedBefore = account.unallocated
        let planned = PotFunding.plan(for: account).reduce(Decimal.zero) { $0 + $1.amount }
        XCTAssertGreaterThan(planned, 0)

        let moved = try PotFunding.fund(account, in: context)

        XCTAssertEqual(moved, planned)
        XCTAssertEqual(account.balance, balance)
        XCTAssertEqual(account.unallocated, unallocatedBefore - moved)
    }
}
