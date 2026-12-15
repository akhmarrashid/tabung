import XCTest
@testable import Tabung

final class BehindScheduleTests: XCTestCase {

    private func d(_ s: String) -> Decimal { Decimal(string: s)! }

    func testShortfallIsTheGapBetweenNeedAndRecentSaving() {
        XCTAssertEqual(
            MoneyCalculator.monthlyShortfall(requiredMonthly: d("500"), recentMonthly: d("300")),
            d("200")
        )
    }

    func testNoShortfallWhenKeepingUp() {
        XCTAssertNil(MoneyCalculator.monthlyShortfall(requiredMonthly: d("500"), recentMonthly: d("500")))
        XCTAssertNil(MoneyCalculator.monthlyShortfall(requiredMonthly: d("500"), recentMonthly: d("900")))
    }

    func testNoShortfallWithoutAMonthlyNeed() {
        XCTAssertNil(MoneyCalculator.monthlyShortfall(requiredMonthly: nil, recentMonthly: 0))
        XCTAssertNil(MoneyCalculator.monthlyShortfall(requiredMonthly: 0, recentMonthly: 0))
    }

    func testAShrinkingPotCountsAsSavingNothing() {
        XCTAssertEqual(
            MoneyCalculator.monthlyShortfall(requiredMonthly: d("500"), recentMonthly: d("-100")),
            d("500")
        )
    }
}
