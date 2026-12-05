import XCTest
@testable import Tabung

/// `TopUpReminderSchedule`: dates only.
final class TopUpReminderScheduleTests: XCTestCase {

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
    }

    func testDayIsClampedToTheMonthsEveryMonthHas() {
        XCTAssertEqual(TopUpReminderSchedule.clampedDay(0), 1)
        XCTAssertEqual(TopUpReminderSchedule.clampedDay(15), 15)
        XCTAssertEqual(TopUpReminderSchedule.clampedDay(31), 28)
    }

    func testDateComponentsUseTheDayAtNineAm() {
        let components = TopUpReminderSchedule.dateComponents(day: 25)
        XCTAssertEqual(components.day, 25)
        XCTAssertEqual(components.hour, 9)
        XCTAssertEqual(components.minute, 0)
        XCTAssertNil(components.month, "no month, so it repeats monthly")
    }

    func testNextDateLaterThisMonth() {
        let next = TopUpReminderSchedule.nextDate(after: date(2026, 5, 10), day: 25, calendar: calendar)
        XCTAssertEqual(next, date(2026, 5, 25, hour: 9))
    }

    func testNextDateRollsToNextMonthOnceTheDayHasPassed() {
        let next = TopUpReminderSchedule.nextDate(after: date(2026, 5, 25, hour: 10), day: 25, calendar: calendar)
        XCTAssertEqual(next, date(2026, 6, 25, hour: 9))
    }

    func testNextDateRollsOverTheYear() {
        let next = TopUpReminderSchedule.nextDate(after: date(2026, 12, 20), day: 1, calendar: calendar)
        XCTAssertEqual(next, date(2027, 1, 1, hour: 9))
    }

    func testOutOfRangeDayIsClamped() {
        let next = TopUpReminderSchedule.nextDate(after: date(2026, 2, 1), day: 31, calendar: calendar)
        XCTAssertEqual(next, date(2026, 2, 28, hour: 9))
    }
}
