import XCTest
import SwiftData
@testable import Tabung

@MainActor
final class SeedDataTests: XCTestCase {

    /// Settings → "Reset to demo data" must leave exactly one copy of the
    /// demo data, no matter how many times it's pressed or what was edited.
    func testResetDoesNotDuplicate() throws {
        let container = try ModelContainer(
            for: Account.self, Pot.self, Transaction.self, Allocation.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        SeedData.insert(into: context)
        try context.save()

        // Simulate a user who edited something before resetting.
        let carService = try context.fetch(FetchDescriptor<Transaction>()).first { $0.note == "Car service" }!
        try TransactionEditing.delete(carService, in: context)

        for _ in 0..<3 {
            try SeedData.reset(context)
            XCTAssertEqual(try context.fetchCount(FetchDescriptor<Account>()), 1)
            XCTAssertEqual(try context.fetchCount(FetchDescriptor<Pot>()), 2)
            XCTAssertEqual(try context.fetchCount(FetchDescriptor<Transaction>()), 7)
            XCTAssertEqual(try context.fetchCount(FetchDescriptor<Allocation>()), 5)
        }
    }
}
