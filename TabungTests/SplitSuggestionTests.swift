import XCTest
import SwiftData
@testable import Tabung

/// `MoneyCalculator.repeatSplit`: value types only.
final class SplitSuggestionTests: XCTestCase {

    private let car = UUID()
    private let house = UUID()

    private func d(_ s: String) -> Decimal { Decimal(string: s)! }

    private func item(_ pot: UUID, _ amount: String) -> AllocationItem {
        AllocationItem(potId: pot, amount: d(amount))
    }

    func testSameAmountsWhenTheyFit() {
        let previous = [item(car, "400"), item(house, "400")]
        XCTAssertEqual(MoneyCalculator.repeatSplit(previous, of: d("800"), for: d("800")), previous)
        XCTAssertEqual(MoneyCalculator.repeatSplit(previous, of: d("800"), for: d("1000")), previous)
    }

    func testScalesDownByShareOfTheDepositWhenTooBig() {
        // Last time: RM 8,000 salary, RM 2,000 to each pot (25% each).
        let previous = [item(car, "2000"), item(house, "2000")]
        let split = MoneyCalculator.repeatSplit(previous, of: d("8000"), for: d("3000"))
        XCTAssertEqual(split, [item(car, "750"), item(house, "750")])
    }

    func testRoundsDownToTheSenAndNeverExceedsTheDeposit() {
        let previous = [item(car, "100"), item(house, "200")]
        let split = MoneyCalculator.repeatSplit(previous, of: d("300"), for: d("100"))
        XCTAssertEqual(split, [item(car, "33.33"), item(house, "66.66")])
        let total = split.reduce(Decimal.zero) { $0 + $1.amount }
        XCTAssertLessThanOrEqual(total, d("100"))
    }

    func testDropsPotsThatWouldGetNothing() {
        let previous = [item(car, "0.01"), item(house, "999.99")]
        let split = MoneyCalculator.repeatSplit(previous, of: d("1000"), for: d("10"))
        XCTAssertEqual(split, [item(house, "9.99")])
    }

    func testNothingForNoAmountOrNoPreviousSplit() {
        XCTAssertTrue(MoneyCalculator.repeatSplit([item(car, "50")], of: d("50"), for: 0).isEmpty)
        XCTAssertTrue(MoneyCalculator.repeatSplit([], of: d("50"), for: d("50")).isEmpty)
        XCTAssertTrue(MoneyCalculator.repeatSplit([item(car, "0")], of: d("50"), for: d("50")).isEmpty)
    }

    func testSplitBiggerThanItsDepositStillFits() {
        // Shouldn't happen, but the result must still fit the new amount.
        let previous = [item(car, "600"), item(house, "600")]
        let split = MoneyCalculator.repeatSplit(previous, of: d("1000"), for: d("600"))
        let total = split.reduce(Decimal.zero) { $0 + $1.amount }
        XCTAssertLessThanOrEqual(total, d("600"))
    }
}

/// `Account.lastSplitDeposit` against the demo data.
@MainActor
final class LastSplitDepositTests: XCTestCase {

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

    func testPicksTheLatestDepositWithAPotSplit() {
        // "Grab refund" is newer than "Salary" but has no split;
        // "Year-end bonus" is the latest split deposit.
        XCTAssertEqual(account.lastSplitDeposit()?.note, "Year-end bonus")
    }

    func testSkipsTheExcludedDeposit() {
        let bonus = account.lastSplitDeposit()!
        XCTAssertEqual(account.lastSplitDeposit(excluding: bonus.id)?.note, "Freelance project")
    }

    func testSkipsDepositsThatOnlyFedDeletedPots() throws {
        // The bonus only went to House. Once House is deleted, the
        // freelance deposit (Car + House) is the latest one still usable.
        let house = account.pots.first { $0.name == "House" }!
        try PotDeletion.delete(house, in: context)
        XCTAssertEqual(account.lastSplitDeposit()?.note, "Freelance project")
    }
}
