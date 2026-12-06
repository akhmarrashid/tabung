import XCTest
import SwiftData
@testable import Tabung

@MainActor
final class TransactionCSVTests: XCTestCase {

    func testSafeTextNeutralisesFormulaStarts() {
        for risky in ["=1+1", "+60123", "-5", "@SUM(A1)", "\tx", "\rx"] {
            XCTAssertEqual(TransactionCSV.safeText(risky), "'" + risky)
        }
        XCTAssertEqual(TransactionCSV.safeText("Salary"), "Salary")
        XCTAssertEqual(TransactionCSV.safeText(""), "")
        XCTAssertEqual(TransactionCSV.safeText("a=b"), "a=b")
    }

    func testQuoteDoublesQuotes() {
        XCTAssertEqual(TransactionCSV.quote("say \"hi\""), "\"say \"\"hi\"\"\"")
    }

    func testBuildExportsEveryTransactionWithSafeNotes() throws {
        let container = try ModelContainer(
            for: Account.self, Pot.self, Transaction.self, Allocation.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        SeedData.insert(into: context)
        try context.save()
        let account = try context.fetch(FetchDescriptor<Account>()).first!

        let evil = Transaction(kind: .spend, amount: Decimal(string: "12.50")!, note: "=HYPERLINK(\"x\")")
        evil.account = account
        context.insert(evil)
        try context.save()

        let all = try context.fetch(FetchDescriptor<Transaction>())
        let lines = TransactionCSV.build(from: all).components(separatedBy: "\n")

        XCTAssertEqual(lines.count, all.count + 1)
        XCTAssertEqual(lines[0], "\"Date\",\"Type\",\"Note\",\"Account\",\"Amount (RM)\",\"Allocation\"")
        XCTAssertTrue(lines.contains { $0.contains("\"'=HYPERLINK(\"\"x\"\")\"") && $0.contains("\"12.50\"") })
        XCTAssertFalse(lines.dropFirst().contains { $0.hasPrefix("\"=") })
    }

    func testWriteFileSavesTheCSV() throws {
        let container = try ModelContainer(
            for: Account.self, Pot.self, Transaction.self, Allocation.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        SeedData.insert(into: context)
        try context.save()
        let all = try context.fetch(FetchDescriptor<Transaction>())

        let url = try TransactionCSV.writeFile(for: all, named: "Tabung-Test-Export.csv")
        defer { try? FileManager.default.removeItem(at: url) }

        let text = try String(contentsOf: url, encoding: .utf8)
        XCTAssertEqual(text, TransactionCSV.build(from: all))
        XCTAssertEqual(url.lastPathComponent, "Tabung-Test-Export.csv")
    }
}
