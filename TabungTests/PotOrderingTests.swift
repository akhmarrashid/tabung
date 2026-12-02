import XCTest
import SwiftData
@testable import Tabung

@MainActor
final class PotOrderingTests: XCTestCase {

    private var container: ModelContainer!
    private var context: ModelContext { container.mainContext }

    override func setUp() async throws {
        container = try ModelContainer(
            for: Account.self, Pot.self, Transaction.self, Allocation.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
    }

    override func tearDown() async throws { container = nil }

    private func makeAccount() -> Account {
        let account = Account(name: "Main")
        context.insert(account)
        for (i, name) in ["A", "B", "C"].enumerated() {
            let pot = Pot(name: name, targetAmount: 100)
            pot.createdAt = Date(timeIntervalSince1970: Double(i))
            pot.account = account
            context.insert(pot)
        }
        return account
    }

    private func names(_ account: Account) -> [String] { account.activePots.map(\.name) }

    func testDefaultOrderIsCreationOrder() {
        XCTAssertEqual(names(makeAccount()), ["A", "B", "C"])
    }

    func testMoveFirstToEnd() {
        let account = makeAccount()
        PotOrdering.move(in: account, from: IndexSet(integer: 0), to: 3)
        XCTAssertEqual(names(account), ["B", "C", "A"])
    }

    func testMoveLastToFront() {
        let account = makeAccount()
        PotOrdering.move(in: account, from: IndexSet(integer: 2), to: 0)
        XCTAssertEqual(names(account), ["C", "A", "B"])
    }

    func testMoveDownOnePlace() {
        let account = makeAccount()
        PotOrdering.move(in: account, from: IndexSet(integer: 0), to: 2)
        XCTAssertEqual(names(account), ["B", "A", "C"])
    }

    func testArchivedPotsAreIgnored() {
        let account = makeAccount()
        account.pots.first { $0.name == "B" }!.isArchived = true
        PotOrdering.move(in: account, from: IndexSet(integer: 0), to: 2)
        XCTAssertEqual(names(account), ["C", "A"])
    }

    func testReorderingDoesNotChangeBalances() throws {
        let account = makeAccount()
        let before = account.balance
        PotOrdering.move(in: account, from: IndexSet(integer: 0), to: 3, context: context)
        XCTAssertEqual(account.balance, before)
    }
}
