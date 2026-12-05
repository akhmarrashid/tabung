import XCTest
@testable import Tabung

/// `MoneyCalculator.topSpends`: value types only.
final class TopSpendsTests: XCTestCase {

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }

    private func d(_ s: String) -> Decimal { Decimal(string: s)! }

    private func date(_ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: 12))!
    }

    private func tx(
        _ kind: TransactionKind, _ amount: String, _ note: String, month: Int = 5, day: Int = 10
    ) -> TransactionSnapshot {
        TransactionSnapshot(
            id: UUID(), kind: kind, amount: d(amount), date: date(month, day), note: note,
            relatedPotId: nil, allocations: []
        )
    }

    /// A spend. Swift can't skip a defaulted unlabelled first parameter, so
    /// `tx("40", "Groceries")` needs its own overload rather than
    /// `kind: TransactionKind = .spend`.
    private func tx(_ amount: String, _ note: String, month: Int = 5, day: Int = 10) -> TransactionSnapshot {
        tx(.spend, amount, note, month: month, day: day)
    }

    private func top(_ transactions: [TransactionSnapshot], limit: Int = 5) -> [SpendGroup] {
        MoneyCalculator.topSpends(transactions, inMonthOf: date(5, 1), limit: limit, calendar: calendar)
    }

    func testNoSpendsGivesNothing() {
        XCTAssertTrue(top([]).isEmpty)
        XCTAssertTrue(top([tx(.addMoney, "500", "Salary")]).isEmpty)
    }

    func testGroupsByNoteIgnoringCaseAndSpaces() {
        let groups = top([
            tx("40", "Groceries"),
            tx("25.50", " groceries "),
            tx("10", "Coffee")
        ])
        XCTAssertEqual(groups, [
            SpendGroup(note: "Groceries", total: d("65.50"), count: 2),
            SpendGroup(note: "Coffee", total: d("10"), count: 1)
        ])
    }

    func testOnlyCountsSpendsInThatMonth() {
        let groups = top([
            tx("30", "Fuel"),
            tx("99", "Fuel", month: 4, day: 30),
            tx("99", "Fuel", month: 6, day: 1),
            tx(.takeFromPot, "50", "Fuel")
        ])
        XCTAssertEqual(groups, [SpendGroup(note: "Fuel", total: d("30"), count: 1)])
    }

    func testLargestFirstAndLimited() {
        let groups = top([
            tx("5", "A"), tx("50", "B"), tx("20", "C"), tx("30", "D")
        ], limit: 3)
        XCTAssertEqual(groups.map(\.note), ["B", "D", "C"])
    }

    func testTiesBreakByNote() {
        XCTAssertEqual(top([tx("10", "Zebra"), tx("10", "apple")]).map(\.note), ["apple", "Zebra"])
    }

    func testEmptyNotesGroupTogether() {
        let groups = top([tx("4", ""), tx("6", "  ")])
        XCTAssertEqual(groups, [SpendGroup(note: "", total: d("10"), count: 2)])
    }

    func testZeroLimitGivesNothing() {
        XCTAssertTrue(top([tx("4", "A")], limit: 0).isEmpty)
    }
}
