import XCTest
@testable import Tabung

/// `MoneyCalculator.noteSuggestions`: value types only.
final class NoteSuggestionsTests: XCTestCase {

    private func tx(_ note: String, day: Int, kind: TransactionKind = .spend) -> TransactionSnapshot {
        TransactionSnapshot(
            id: UUID(), kind: kind, amount: 10,
            date: Date(timeIntervalSince1970: Double(day) * 86_400),
            note: note, relatedPotId: nil, allocations: []
        )
    }

    func testMostUsedFirstThenMostRecent() {
        let list = [tx("Lunch", day: 1), tx("Petrol", day: 2), tx("lunch ", day: 3), tx("Grab", day: 4)]
        XCTAssertEqual(MoneyCalculator.noteSuggestions(list), ["lunch", "Grab", "Petrol"])
    }

    func testOnlySpendsAndNoEmptyNotes() {
        let list = [tx("Salary", day: 1, kind: .addMoney), tx("", day: 2), tx("  ", day: 3), tx("Tea", day: 4)]
        XCTAssertEqual(MoneyCalculator.noteSuggestions(list), ["Tea"])
    }

    func testQueryFiltersAndSkipsExactMatch() {
        let list = [tx("Lunch", day: 1), tx("Lunch with Sam", day: 2), tx("Petrol", day: 3)]
        XCTAssertEqual(MoneyCalculator.noteSuggestions(list, matching: "lun"), ["Lunch with Sam", "Lunch"])
        XCTAssertEqual(MoneyCalculator.noteSuggestions(list, matching: " LUNCH "), ["Lunch with Sam"])
    }

    func testLimit() {
        let list = [tx("A", day: 1), tx("B", day: 2), tx("C", day: 3)]
        XCTAssertEqual(MoneyCalculator.noteSuggestions(list, limit: 2), ["C", "B"])
        XCTAssertEqual(MoneyCalculator.noteSuggestions(list, limit: 0), [])
    }
}
