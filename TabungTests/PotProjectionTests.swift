import XCTest
@testable import Tabung

/// `PotPace.projectedFinish`: value types only.
final class PotProjectionTests: XCTestCase {

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }

    private var now: Date {
        calendar.date(from: DateComponents(year: 2026, month: 11, day: 20))!
    }

    private func pace(months: Int?) -> PotPace {
        PotPace(remaining: 500, monthlyRate: 100, monthsToTarget: months)
    }

    func testAddsMonthsToNow() {
        let finish = pace(months: 5).projectedFinish(asOf: now, calendar: calendar)
        let expected = calendar.date(from: DateComponents(year: 2027, month: 4, day: 20))!
        XCTAssertEqual(finish, expected)
    }

    func testNilWhenNotGrowing() {
        XCTAssertNil(pace(months: nil).projectedFinish(asOf: now, calendar: calendar))
    }

    func testNilWhenAlreadyReached() {
        XCTAssertNil(pace(months: 0).projectedFinish(asOf: now, calendar: calendar))
    }
}
