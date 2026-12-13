import XCTest
@testable import Tabung

/// `MoneyCalculator.spendTrends` and `bestSavingMonth`: value types only.
final class SpendTrendsTests: XCTestCase {

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }

    private func d(_ s: String) -> Decimal { Decimal(string: s)! }

    private func date(_ month: Int, _ day: Int = 10) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: 12))!
    }

    private func spend(_ amount: String, _ note: String, month: Int) -> TransactionSnapshot {
        TransactionSnapshot(
            id: UUID(), kind: .spend, amount: d(amount), date: date(month), note: note,
            relatedPotId: nil, allocations: []
        )
    }

    private func deposit(_ pot: UUID, _ amount: String, month: Int) -> TransactionSnapshot {
        TransactionSnapshot(
            id: UUID(), kind: .addMoney, amount: d(amount), date: date(month), note: "",
            relatedPotId: nil, allocations: [AllocationItem(potId: pot, amount: d(amount))]
        )
    }

    private func move(_ kind: TransactionKind, _ pot: UUID, _ amount: String, month: Int) -> TransactionSnapshot {
        TransactionSnapshot(
            id: UUID(), kind: kind, amount: d(amount), date: date(month), note: "",
            relatedPotId: pot, allocations: []
        )
    }

    private func trends(_ transactions: [TransactionSnapshot]) -> [SpendTrend] {
        MoneyCalculator.spendTrends(transactions, inMonthOf: date(5, 1), calendar: calendar)
    }

    func testNoSpendsGivesNoTrends() {
        XCTAssertTrue(trends([]).isEmpty)
    }

    func testComparesWithSameNoteLastMonth() {
        let result = trends([
            spend("100", "Groceries", month: 5),
            spend("80", " groceries ", month: 4),
        ])
        XCTAssertEqual(result.count, 1)
        XCTAssertEqual(result[0].previousTotal, d("80"))
        XCTAssertEqual(result[0].change, d("20"))
        XCTAssertTrue(result[0].hasPrevious)
    }

    func testNewNoteHasNoPrevious() {
        let result = trends([spend("50", "Fuel", month: 5), spend("30", "Other", month: 4)])
        XCTAssertEqual(result[0].previousTotal, 0)
        XCTAssertFalse(result[0].hasPrevious)
    }

    func testJanuaryLooksBackToDecember() {
        let jan = date(1, 1)
        let dec = calendar.date(from: DateComponents(year: 2025, month: 12, day: 5, hour: 12))!
        let old = TransactionSnapshot(
            id: UUID(), kind: .spend, amount: d("40"), date: dec, note: "Fuel",
            relatedPotId: nil, allocations: []
        )
        let result = MoneyCalculator.spendTrends(
            [old, spend("60", "Fuel", month: 1)], inMonthOf: jan, calendar: calendar)
        XCTAssertEqual(result[0].change, d("20"))
    }

    func testBestSavingMonthPicksLargestNetGain() {
        let pot = UUID()
        let best = MoneyCalculator.bestSavingMonth(potId: pot, transactions: [
            deposit(pot, "100", month: 3),
            deposit(pot, "300", month: 4),
            move(.takeFromPot, pot, "250", month: 4),
            deposit(pot, "120", month: 5),
        ], calendar: calendar)
        XCTAssertEqual(best?.amount, d("120"))
        XCTAssertEqual(best?.month, calendar.date(from: DateComponents(year: 2026, month: 5, day: 1)))
    }

    func testBestSavingMonthTieGoesToEarlier() {
        let pot = UUID()
        let best = MoneyCalculator.bestSavingMonth(potId: pot, transactions: [
            move(.moveToPot, pot, "50", month: 6),
            deposit(pot, "50", month: 2),
        ], calendar: calendar)
        XCTAssertEqual(best?.month, calendar.date(from: DateComponents(year: 2026, month: 2, day: 1)))
    }

    func testBestSavingMonthNilWithoutGain() {
        let pot = UUID()
        XCTAssertNil(MoneyCalculator.bestSavingMonth(potId: pot, transactions: [], calendar: calendar))
        XCTAssertNil(MoneyCalculator.bestSavingMonth(
            potId: pot, transactions: [move(.takeFromPot, pot, "10", month: 3), deposit(UUID(), "5", month: 3)],
            calendar: calendar))
    }
}
