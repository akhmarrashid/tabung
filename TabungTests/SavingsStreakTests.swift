import XCTest
@testable import Tabung

/// `MoneyCalculator.savingsStreak`: value types only.
final class SavingsStreakTests: XCTestCase {

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }

    private func date(_ year: Int, _ month: Int, _ day: Int = 15) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12))!
    }

    private func month(_ year: Int, _ month: Int, saved: String) -> MonthSummary {
        MonthSummary(
            month: calendar.date(from: DateComponents(year: year, month: month, day: 1))!,
            moneyIn: 0, spent: 0, savedToPots: Decimal(string: saved)!
        )
    }

    private func streak(_ summaries: [MonthSummary], now: Date) -> Int {
        MoneyCalculator.savingsStreak(summaries, asOf: now, calendar: calendar)
    }

    func testNoSummariesIsZero() {
        XCTAssertEqual(streak([], now: date(2026, 5)), 0)
    }

    func testCountsConsecutiveMonthsIncludingThisOne() {
        let summaries = [month(2026, 5, saved: "100"), month(2026, 4, saved: "50"), month(2026, 3, saved: "10")]
        XCTAssertEqual(streak(summaries, now: date(2026, 5)), 3)
    }

    func testThisMonthWithoutSavingsDoesNotBreakStreak() {
        let summaries = [month(2026, 5, saved: "0"), month(2026, 4, saved: "50"), month(2026, 3, saved: "10")]
        XCTAssertEqual(streak(summaries, now: date(2026, 5)), 2)
    }

    func testGapBreaksStreak() {
        let summaries = [month(2026, 5, saved: "100"), month(2026, 3, saved: "50")]
        XCTAssertEqual(streak(summaries, now: date(2026, 5)), 1)
    }

    func testNetNegativeMonthBreaksStreak() {
        let summaries = [month(2026, 5, saved: "100"), month(2026, 4, saved: "-20"), month(2026, 3, saved: "50")]
        XCTAssertEqual(streak(summaries, now: date(2026, 5)), 1)
    }

    func testOldSavingsOnlyIsZero() {
        XCTAssertEqual(streak([month(2026, 2, saved: "100")], now: date(2026, 5)), 0)
    }

    func testStreakSpansYearBoundary() {
        let summaries = [month(2026, 1, saved: "5"), month(2025, 12, saved: "5")]
        XCTAssertEqual(streak(summaries, now: date(2026, 1)), 2)
    }
}
