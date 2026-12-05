import XCTest
@testable import Tabung

/// `MoneyCalculator.monthlySummaries` and `topUpAmount`: value types only.
final class MonthlySummaryTests: XCTestCase {

    private let pot = UUID()

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }

    private func d(_ s: String) -> Decimal { Decimal(string: s)! }

    private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12))!
    }

    private func tx(_ kind: TransactionKind, _ amount: String, on date: Date) -> TransactionSnapshot {
        TransactionSnapshot(
            id: UUID(), kind: kind, amount: d(amount), date: date, note: "",
            relatedPotId: kind == .takeFromPot || kind == .moveToPot ? pot : nil,
            allocations: []
        )
    }

    func testNoTransactionsGivesNoMonths() {
        XCTAssertTrue(MoneyCalculator.monthlySummaries([], calendar: calendar).isEmpty)
    }

    func testGroupsByMonthNewestFirst() {
        let summaries = MoneyCalculator.monthlySummaries([
            tx(.addMoney, "5000", on: date(2026, 4, 1)),
            tx(.spend, "200", on: date(2026, 5, 10)),
            tx(.addMoney, "3000", on: date(2026, 5, 2)),
            tx(.spend, "100", on: date(2026, 5, 20))
        ], calendar: calendar)

        XCTAssertEqual(summaries.count, 2)
        XCTAssertEqual(summaries[0].month, calendar.date(from: DateComponents(year: 2026, month: 5, day: 1)))
        XCTAssertEqual(summaries[0].moneyIn, d("3000"))
        XCTAssertEqual(summaries[0].spent, d("300"))
        XCTAssertEqual(summaries[0].net, d("2700"))
        XCTAssertEqual(summaries[1].moneyIn, d("5000"))
        XCTAssertEqual(summaries[1].spent, 0)
    }

    func testNetIsNegativeWhenSpendingExceedsDeposits() {
        let summaries = MoneyCalculator.monthlySummaries([
            tx(.addMoney, "100", on: date(2026, 6, 1)),
            tx(.spend, "250.50", on: date(2026, 6, 2))
        ], calendar: calendar)
        XCTAssertEqual(summaries.first?.net, d("-150.50"))
    }

    func testPotMovesCountAsSavingsNotMoneyInOrSpent() {
        let summaries = MoneyCalculator.monthlySummaries([
            tx(.moveToPot, "400", on: date(2026, 7, 5)),
            tx(.takeFromPot, "100", on: date(2026, 7, 6)),
            tx(.addMoney, "50", on: date(2026, 8, 1))
        ], calendar: calendar)
        XCTAssertEqual(summaries.count, 2)
        XCTAssertEqual(summaries[0].moneyIn, d("50"))
        XCTAssertEqual(summaries[0].savedToPots, 0)
        XCTAssertEqual(summaries[1].moneyIn, 0)
        XCTAssertEqual(summaries[1].spent, 0)
        XCTAssertEqual(summaries[1].savedToPots, d("300"))
    }

    func testDepositSplitsCountAsSaved() {
        let salary = TransactionSnapshot(
            id: UUID(), kind: .addMoney, amount: d("8000"), date: date(2026, 9, 1), note: "Salary",
            relatedPotId: nil,
            allocations: [AllocationItem(potId: pot, amount: d("2000")), AllocationItem(potId: UUID(), amount: d("1500.50"))]
        )
        let summaries = MoneyCalculator.monthlySummaries([
            salary,
            tx(.takeFromPot, "500", on: date(2026, 9, 20)),
            tx(.spend, "500", on: date(2026, 9, 20))
        ], calendar: calendar)
        XCTAssertEqual(summaries.count, 1)
        XCTAssertEqual(summaries[0].moneyIn, d("8000"))
        XCTAssertEqual(summaries[0].spent, d("500"))
        XCTAssertEqual(summaries[0].savedToPots, d("3000.50"))
    }

    func testSavedToPotsCanBeNegative() {
        let summaries = MoneyCalculator.monthlySummaries([
            tx(.takeFromPot, "250", on: date(2026, 10, 3))
        ], calendar: calendar)
        XCTAssertEqual(summaries.first?.savedToPots, d("-250"))
    }

    func testMonthBoundariesUseTheCalendar() {
        let summaries = MoneyCalculator.monthlySummaries([
            tx(.addMoney, "1", on: date(2026, 1, 31)),
            tx(.addMoney, "2", on: date(2026, 2, 1))
        ], calendar: calendar)
        XCTAssertEqual(summaries.map(\.moneyIn), [d("2"), d("1")])
    }

    // MARK: - Top-up amount

    func testTopUpIsRemainingWhenEnoughIsUnallocated() {
        XCTAssertEqual(MoneyCalculator.topUpAmount(target: d("1000"), balance: d("400"), unallocated: d("900")), d("600"))
    }

    func testTopUpIsCappedAtUnallocated() {
        XCTAssertEqual(MoneyCalculator.topUpAmount(target: d("1000"), balance: d("400"), unallocated: d("250.75")), d("250.75"))
    }

    func testTopUpIsZeroWhenFullNoTargetOrNothingUnallocated() {
        XCTAssertEqual(MoneyCalculator.topUpAmount(target: d("1000"), balance: d("1000"), unallocated: d("500")), 0)
        XCTAssertEqual(MoneyCalculator.topUpAmount(target: d("1000"), balance: d("1200"), unallocated: d("500")), 0)
        XCTAssertEqual(MoneyCalculator.topUpAmount(target: 0, balance: 0, unallocated: d("500")), 0)
        XCTAssertEqual(MoneyCalculator.topUpAmount(target: d("1000"), balance: d("100"), unallocated: 0), 0)
        XCTAssertEqual(MoneyCalculator.topUpAmount(target: d("1000"), balance: d("100"), unallocated: d("-5")), 0)
    }
}
