import XCTest
@testable import Tabung

/// `MoneyCalculator.potSavings`: value types only.
final class PotSavingsTests: XCTestCase {

    private let car = UUID()
    private let house = UUID()

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }

    private func d(_ s: String) -> Decimal { Decimal(string: s)! }

    private func date(_ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: 12))!
    }

    private func deposit(_ amount: String, car carAmount: String, house houseAmount: String, on date: Date) -> TransactionSnapshot {
        TransactionSnapshot(
            id: UUID(), kind: .addMoney, amount: d(amount), date: date, note: "",
            relatedPotId: nil,
            allocations: [
                AllocationItem(potId: car, amount: d(carAmount)),
                AllocationItem(potId: house, amount: d(houseAmount))
            ]
        )
    }

    private func move(_ kind: TransactionKind, _ amount: String, pot: UUID, on date: Date) -> TransactionSnapshot {
        TransactionSnapshot(
            id: UUID(), kind: kind, amount: d(amount), date: date, note: "",
            relatedPotId: pot, allocations: []
        )
    }

    func testNoTransactionsGivesNothing() {
        XCTAssertTrue(MoneyCalculator.potSavings([], inMonthOf: date(5, 1), calendar: calendar).isEmpty)
    }

    func testSumsDepositSplitsAndMovesForTheMonthOnly() {
        let result = MoneyCalculator.potSavings([
            deposit("800", car: "500", house: "300", on: date(5, 2)),
            move(.moveToPot, "100", pot: house, on: date(5, 20)),
            deposit("800", car: "400", house: "400", on: date(4, 28))
        ], inMonthOf: date(5, 15), calendar: calendar)

        XCTAssertEqual(result, [
            PotSaving(potId: car, amount: d("500")),
            PotSaving(potId: house, amount: d("400"))
        ])
    }

    func testMovingOutIsNegativeAndSortsLast() {
        let result = MoneyCalculator.potSavings([
            deposit("300", car: "300", house: "0", on: date(5, 2)),
            move(.takeFromPot, "50", pot: house, on: date(5, 9))
        ], inMonthOf: date(5, 1), calendar: calendar)

        XCTAssertEqual(result, [
            PotSaving(potId: car, amount: d("300")),
            PotSaving(potId: house, amount: d("-50"))
        ])
    }

    func testPotWithNoNetChangeIsLeftOut() {
        let result = MoneyCalculator.potSavings([
            move(.moveToPot, "100", pot: car, on: date(5, 2)),
            move(.takeFromPot, "100", pot: car, on: date(5, 3))
        ], inMonthOf: date(5, 1), calendar: calendar)

        XCTAssertTrue(result.isEmpty)
    }

    func testSpendingNeverCounts() {
        let spend = TransactionSnapshot(
            id: UUID(), kind: .spend, amount: d("20"), date: date(5, 4), note: "",
            relatedPotId: nil, allocations: []
        )
        XCTAssertTrue(MoneyCalculator.potSavings([spend], inMonthOf: date(5, 1), calendar: calendar).isEmpty)
    }

    func testTotalMatchesMonthlySummary() {
        let transactions = [
            deposit("800", car: "500", house: "300", on: date(5, 2)),
            move(.takeFromPot, "50", pot: house, on: date(5, 9)),
            move(.moveToPot, "70", pot: car, on: date(5, 10))
        ]
        let total = MoneyCalculator.potSavings(transactions, inMonthOf: date(5, 1), calendar: calendar)
            .reduce(Decimal.zero) { $0 + $1.amount }
        let summary = MoneyCalculator.monthlySummaries(transactions, calendar: calendar)[0]
        XCTAssertEqual(total, summary.savedToPots)
    }
}
