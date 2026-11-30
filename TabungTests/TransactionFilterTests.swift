import XCTest
@testable import Tabung

/// `TransactionFilter`: value types only, no SwiftData.
final class TransactionFilterTests: XCTestCase {

    private let car = UUID()
    private let house = UUID()
    private var potNames: [UUID: String] { [car: "Car", house: "House"] }

    private func d(_ s: String) -> Decimal { Decimal(string: s)! }

    private func tx(
        _ kind: TransactionKind,
        _ amount: String,
        note: String = "",
        pot: UUID? = nil,
        split: [UUID] = []
    ) -> TransactionSnapshot {
        TransactionSnapshot(
            id: UUID(), kind: kind, amount: d(amount), date: .now, note: note,
            relatedPotId: pot,
            allocations: split.map { AllocationItem(potId: $0, amount: d("1")) }
        )
    }

    private lazy var salary = tx(.addMoney, "8000", note: "Salary", split: [car, house])
    private lazy var groceries = tx(.spend, "120.50", note: "Groceries")
    private lazy var carService = tx(.takeFromPot, "300", note: "Car service", pot: car)
    private lazy var bonus = tx(.addMoney, "1200", note: "Year-end bonus", split: [house])
    private lazy var cafe = tx(.spend, "4", note: "Café latte")

    private var all: [TransactionSnapshot] { [salary, groceries, carService, bonus, cafe] }

    private func notes(_ filter: TransactionFilter) -> [String] {
        all.filter { filter.matches($0, potNames: potNames) }.map(\.note)
    }

    func testEmptyFilterMatchesEverything() {
        let filter = TransactionFilter(query: "   ")
        XCTAssertFalse(filter.isActive)
        XCTAssertEqual(notes(filter).count, all.count)
    }

    func testKind() {
        let filter = TransactionFilter(kind: .spend)
        XCTAssertTrue(filter.isActive)
        XCTAssertEqual(notes(filter), ["Groceries", "Café latte"])
    }

    func testPotMatchesAllocationsAndTransfers() {
        XCTAssertEqual(notes(TransactionFilter(potId: car)), ["Salary", "Car service"])
        XCTAssertEqual(notes(TransactionFilter(potId: house)), ["Salary", "Year-end bonus"])
    }

    func testKindAndPotCombine() {
        XCTAssertEqual(notes(TransactionFilter(kind: .addMoney, potId: car)), ["Salary"])
    }

    func testNoteIsCaseAndAccentInsensitive() {
        XCTAssertEqual(notes(TransactionFilter(query: "GROCER")), ["Groceries"])
        XCTAssertEqual(notes(TransactionFilter(query: "cafe")), ["Café latte"])
    }

    func testPotName() {
        XCTAssertEqual(notes(TransactionFilter(query: "house")), ["Salary", "Year-end bonus"])
    }

    func testAmount() {
        XCTAssertEqual(notes(TransactionFilter(query: "1,200")), ["Year-end bonus"])
        XCTAssertEqual(notes(TransactionFilter(query: "RM 120.50")), ["Groceries"])
        XCTAssertEqual(notes(TransactionFilter(query: "rm8000")), ["Salary"])
    }

    func testTextWithDigitsIsNotAnAmountSearch() {
        // "Q4" must not match the RM 4 latte.
        XCTAssertEqual(notes(TransactionFilter(query: "Q4")), [])
    }

    func testQueryCombinesWithKind() {
        XCTAssertEqual(notes(TransactionFilter(kind: .takeFromPot, query: "car")), ["Car service"])
    }
}
