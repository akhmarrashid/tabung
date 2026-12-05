import XCTest
import SwiftData
@testable import Tabung

/// `MoneyCalculator.potHistory`: value types only.
final class PotHistoryTests: XCTestCase {

    private let pot = UUID()
    private let other = UUID()

    private func d(_ s: String) -> Decimal { Decimal(string: s)! }

    private func day(_ n: Int) -> Date {
        Date(timeIntervalSince1970: TimeInterval(n) * 86_400)
    }

    private func deposit(_ amount: String, split: [(UUID, String)], on date: Date) -> TransactionSnapshot {
        TransactionSnapshot(
            id: UUID(), kind: .addMoney, amount: d(amount), date: date, note: "",
            relatedPotId: nil,
            allocations: split.map { AllocationItem(potId: $0.0, amount: d($0.1)) }
        )
    }

    private func move(_ kind: TransactionKind, _ amount: String, pot potId: UUID, on date: Date) -> TransactionSnapshot {
        TransactionSnapshot(
            id: UUID(), kind: kind, amount: d(amount), date: date, note: "",
            relatedPotId: potId, allocations: []
        )
    }

    func testNoTransactionsGivesNoHistory() {
        XCTAssertTrue(MoneyCalculator.potHistory(potId: pot, transactions: []).isEmpty)
    }

    func testNewestFirstWithRunningBalance() {
        let salary = deposit("1000", split: [(pot, "400"), (other, "100")], on: day(1))
        let topUp = move(.moveToPot, "50", pot: pot, on: day(2))
        let out = move(.takeFromPot, "120", pot: pot, on: day(3))

        let history = MoneyCalculator.potHistory(potId: pot, transactions: [out, salary, topUp])

        XCTAssertEqual(history.map(\.transactionId), [out.id, topUp.id, salary.id])
        XCTAssertEqual(history.map(\.change), [d("-120"), d("50"), d("400")])
        XCTAssertEqual(history.map(\.balanceAfter), [d("330"), d("450"), d("400")])
    }

    func testSkipsTransactionsThatDoNotTouchThePot() {
        let spend = TransactionSnapshot(
            id: UUID(), kind: .spend, amount: d("10"), date: day(1), note: "",
            relatedPotId: nil, allocations: []
        )
        let otherPot = move(.moveToPot, "20", pot: other, on: day(2))
        let unsplit = deposit("500", split: [], on: day(3))

        XCTAssertTrue(MoneyCalculator.potHistory(potId: pot, transactions: [spend, otherPot, unsplit]).isEmpty)
    }

    func testSameDateKeepsTheGivenOrder() {
        let first = move(.moveToPot, "100", pot: pot, on: day(5))
        let second = move(.takeFromPot, "30", pot: pot, on: day(5))

        let history = MoneyCalculator.potHistory(potId: pot, transactions: [first, second])

        XCTAssertEqual(history.map(\.transactionId), [second.id, first.id])
        XCTAssertEqual(history.map(\.balanceAfter), [d("70"), d("100")])
    }

    func testLatestBalanceMatchesPotBalance() {
        let transactions = [
            deposit("800", split: [(pot, "400")], on: day(1)),
            move(.takeFromPot, "75.25", pot: pot, on: day(2)),
            move(.moveToPot, "10.10", pot: pot, on: day(3))
        ]
        let history = MoneyCalculator.potHistory(potId: pot, transactions: transactions)
        XCTAssertEqual(history.first?.balanceAfter, MoneyCalculator.potBalance(potId: pot, transactions: transactions))
    }
}

/// `Pot.history` against the demo data.
@MainActor
final class PotHistoryModelTests: XCTestCase {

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

    func testCarHistoryFromDemoData() {
        let car = account.pots.first { $0.name == "Car" }!
        let history = car.history

        // Salary +2,000, Freelance project +400, Car service −300.
        XCTAssertEqual(history.map(\.change), [d("-300"), d("400"), d("2000")])
        XCTAssertEqual(history.map(\.balanceAfter), [d("2100"), d("2400"), d("2000")])
        XCTAssertEqual(history.first?.balanceAfter, car.currentAmount)
    }
}
