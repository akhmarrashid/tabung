import XCTest
import SwiftData
@testable import Tabung

/// `Backup`: the JSON backup and restore, against the demo data
/// (1 account, Car and House pots, 7 transactions, 5 allocations).
@MainActor
final class BackupTests: XCTestCase {

    private var container: ModelContainer!
    private var context: ModelContext { container.mainContext }

    private func makeContainer() throws -> ModelContainer {
        try ModelContainer(
            for: Account.self, Pot.self, Transaction.self, Allocation.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
    }

    override func setUp() async throws {
        container = try makeContainer()
        SeedData.insert(into: context)
        try context.save()
    }

    override func tearDown() async throws {
        container = nil
    }

    private let stamp = Date(timeIntervalSince1970: 1_700_000_000)

    private func d(_ s: String) -> Decimal { Decimal(string: s)! }

    private func accounts(in context: ModelContext) throws -> [Account] {
        try context.fetch(FetchDescriptor<Account>(sortBy: [SortDescriptor(\.createdAt)]))
    }

    private func count<T: PersistentModel>(_ type: T.Type, in context: ModelContext) throws -> Int {
        try context.fetchCount(FetchDescriptor<T>())
    }

    private func currentBackup() throws -> BackupFile {
        Backup.make(from: try accounts(in: context), exportedAt: stamp)
    }

    /// Encodes `file` and reads it back, the way a saved file would be.
    private func readBack(_ file: BackupFile) throws -> BackupFile {
        try Backup.read(try Backup.encode(file))
    }

    func testBackupCoversEverything() throws {
        let file = try currentBackup()
        XCTAssertEqual(file.format, "tabung-backup")
        XCTAssertEqual(file.accounts.count, 1)
        XCTAssertEqual(file.potCount, 2)
        XCTAssertEqual(file.transactionCount, 7)
        XCTAssertEqual(file.accounts[0].transactions.flatMap(\.allocations).count, 5)
    }

    func testFileSurvivesEncodingAndReading() throws {
        let file = try currentBackup()
        XCTAssertEqual(try readBack(file), file)
    }

    func testRestoreIntoEmptyAppRebuildsTheSameBooks() throws {
        let original = try currentBackup()
        let data = try Backup.encode(original)

        let fresh = try makeContainer()
        try Backup.restore(try Backup.read(data), into: fresh.mainContext)

        let restored = try accounts(in: fresh.mainContext)
        XCTAssertEqual(Backup.make(from: restored, exportedAt: stamp), original)
        XCTAssertEqual(restored[0].pots.first { $0.name == "Car" }?.currentAmount, d("2100"))
        XCTAssertEqual(restored[0].pots.first { $0.name == "House" }?.currentAmount, d("3600"))
    }

    func testRestoreOverTheSameDataDoesNotDuplicate() throws {
        let original = try currentBackup()
        try Backup.restore(original, into: context)

        XCTAssertEqual(try count(Account.self, in: context), 1)
        XCTAssertEqual(try count(Pot.self, in: context), 2)
        XCTAssertEqual(try count(Transaction.self, in: context), 7)
        XCTAssertEqual(try count(Allocation.self, in: context), 5)
        XCTAssertEqual(Backup.make(from: try accounts(in: context), exportedAt: stamp), original)
    }

    func testRestoreReplacesWhatIsThere() throws {
        let original = try currentBackup()
        context.insert(Account(name: "Extra", initialBalance: d("10")))
        try context.save()
        XCTAssertEqual(try count(Account.self, in: context), 2)

        try Backup.restore(original, into: context)

        let names = try accounts(in: context).map(\.name)
        XCTAssertEqual(names, ["Savings Account"])
    }

    func testArchivedPotsAndTargetDatesAreKept() throws {
        let account = try accounts(in: context)[0]
        let house = account.pots.first { $0.name == "House" }!
        house.isArchived = true
        house.targetDate = Date(timeIntervalSince1970: 1_800_000_000)
        house.note = "Deposit for a flat"
        house.sortOrder = 3
        try context.save()

        let original = try currentBackup()
        let fresh = try makeContainer()
        try Backup.restore(try readBack(original), into: fresh.mainContext)

        let restored = try accounts(in: fresh.mainContext)[0].pots.first { $0.name == "House" }!
        XCTAssertTrue(restored.isArchived)
        XCTAssertEqual(restored.targetDate, Date(timeIntervalSince1970: 1_800_000_000))
        XCTAssertEqual(restored.note, "Deposit for a flat")
        XCTAssertEqual(restored.sortOrder, 3)
    }

    func testAmountsKeepEveryCent() throws {
        let account = try accounts(in: context)[0]
        account.initialBalance = d("1234567.89")
        try context.save()

        let fresh = try makeContainer()
        try Backup.restore(try readBack(try currentBackup()), into: fresh.mainContext)

        XCTAssertEqual(try accounts(in: fresh.mainContext)[0].initialBalance, d("1234567.89"))
    }

    func testRefusesAFileThatIsNotABackup() {
        XCTAssertThrowsError(try Backup.read(Data("hello".utf8))) {
            XCTAssertEqual($0 as? Backup.Failure, .notABackup)
        }
        XCTAssertThrowsError(try Backup.read(Data("{}".utf8))) {
            XCTAssertEqual($0 as? Backup.Failure, .notABackup)
        }
    }

    func testRefusesAWrongFormatName() throws {
        var file = try currentBackup()
        file.format = "something-else"
        XCTAssertThrowsError(try readBack(file)) {
            XCTAssertEqual($0 as? Backup.Failure, .notABackup)
        }
    }

    func testRefusesABackupFromANewerVersion() throws {
        var file = try currentBackup()
        file.version = Backup.currentVersion + 1
        XCTAssertThrowsError(try readBack(file)) {
            XCTAssertEqual($0 as? Backup.Failure, .newerVersion(Backup.currentVersion + 1))
        }
    }

    func testRefusesAnUnreadableAmount() throws {
        var file = try currentBackup()
        file.accounts[0].transactions[0].amount = "12abc"
        XCTAssertThrowsError(try readBack(file)) {
            XCTAssertEqual($0 as? Backup.Failure, .badAmount("12abc"))
        }
    }

    func testRefusesARepeatedID() throws {
        var file = try currentBackup()
        file.accounts[0].transactions[1].id = file.accounts[0].transactions[0].id
        XCTAssertThrowsError(try readBack(file)) {
            XCTAssertEqual($0 as? Backup.Failure, .duplicateID)
        }
    }

    func testRefusesAnAllocationToAMissingPot() throws {
        var file = try currentBackup()
        let index = file.accounts[0].transactions.firstIndex { !$0.allocations.isEmpty }!
        file.accounts[0].transactions[index].allocations[0].potID = UUID()
        XCTAssertThrowsError(try readBack(file)) {
            XCTAssertEqual($0 as? Backup.Failure, .unknownPot)
        }
    }

    func testRejectedFileLeavesTheDataAlone() throws {
        var file = try currentBackup()
        file.accounts[0].initialBalance = "oops"

        XCTAssertThrowsError(try Backup.restore(file, into: context))

        XCTAssertEqual(try count(Account.self, in: context), 1)
        XCTAssertEqual(try count(Transaction.self, in: context), 7)
    }

    func testParseAmountIsStrict() {
        XCTAssertEqual(Backup.parseAmount("120.5"), d("120.5"))
        XCTAssertEqual(Backup.parseAmount("-12"), d("-12"))
        XCTAssertEqual(Backup.parseAmount("0"), d("0"))
        XCTAssertNil(Backup.parseAmount(""))
        XCTAssertNil(Backup.parseAmount("1e3"))
        XCTAssertNil(Backup.parseAmount("RM 5"))
        XCTAssertNil(Backup.parseAmount("5,00"))
        XCTAssertNil(Backup.parseAmount("1.2.3"))
        XCTAssertNil(Backup.parseAmount("1-2"))
        XCTAssertNil(Backup.parseAmount("-"))
    }
}
