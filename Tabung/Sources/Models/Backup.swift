import Foundation
import SwiftData

// MARK: - Backup file
//
// A full copy of every account, pot, transaction and allocation as JSON, so
// the data can be kept in Files / iCloud Drive and put back after a lost
// phone, a reinstall or a bad reset. The CSV export can't do that: it drops
// pots, ids and archived pots.
//
// Amounts are written as plain decimal strings ("120.5"), never as JSON
// numbers, so no Ringgit is ever rounded through a Double. Pot balances are
// not stored: they are recomputed from the transactions, as always.
//
// Fields added to these types later must be optional so older backups still
// open.

struct BackupFile: Codable, Equatable {
    var format: String
    var version: Int
    var exportedAt: Date
    var accounts: [BackupAccount]

    var potCount: Int { accounts.reduce(0) { $0 + $1.pots.count } }
    var transactionCount: Int { accounts.reduce(0) { $0 + $1.transactions.count } }
}

struct BackupAccount: Codable, Equatable {
    var id: UUID
    var name: String
    var bankName: String
    var icon: String
    var colorHex: String
    var initialBalance: String
    var createdAt: Date
    var pots: [BackupPot]
    var transactions: [BackupTransaction]
}

struct BackupPot: Codable, Equatable {
    var id: UUID
    var name: String
    var targetAmount: String
    var icon: String
    var colorHex: String
    var createdAt: Date
    var isArchived: Bool
    var sortOrder: Int
    var targetDate: Date?
    var note: String
}

struct BackupTransaction: Codable, Equatable {
    var id: UUID
    var kind: TransactionKind
    var amount: String
    var note: String
    var date: Date
    var createdAt: Date
    var relatedPotID: UUID?
    var allocations: [BackupAllocation]
}

struct BackupAllocation: Codable, Equatable {
    var id: UUID
    var potID: UUID
    var amount: String
}

// MARK: - Making, reading and restoring

enum Backup {
    static let format = "tabung-backup"
    static let currentVersion = 1

    enum Failure: Error, Equatable, LocalizedError {
        /// Not JSON, or not shaped like a Tabung backup.
        case notABackup
        /// Written by a newer version of Tabung than this one.
        case newerVersion(Int)
        /// An amount that isn't a plain decimal number.
        case badAmount(String)
        /// Two accounts, pots, transactions or allocations share an id.
        case duplicateID
        /// A transaction names a pot that isn't in its account.
        case unknownPot

        var errorDescription: String? {
            switch self {
            case .notABackup:
                return "This file isn't a Tabung backup."
            case let .newerVersion(version):
                return "This backup was made by a newer version of Tabung (format \(version)). Update the app, then try again."
            case let .badAmount(text):
                return "The backup has an amount that can't be read (\u{201C}\(text)\u{201D})."
            case .duplicateID:
                return "The backup lists the same item twice, so it can't be trusted."
            case .unknownPot:
                return "The backup has a transaction that refers to a pot it doesn't contain."
            }
        }
    }

    // MARK: Amounts

    static func amountString(_ value: Decimal) -> String {
        value.description
    }

    /// A plain decimal such as "-12", "120.5" or "0.01"; nothing else.
    static func parseAmount(_ text: String) -> Decimal? {
        var body = Substring(text)
        if body.first == "-" { body = body.dropFirst() }
        let dots = body.filter { $0 == "." }.count
        guard dots <= 1,
              body.contains(where: { $0 >= "0" && $0 <= "9" }),
              body.allSatisfy({ ($0 >= "0" && $0 <= "9") || $0 == "." })
        else { return nil }
        guard let value = Decimal(string: text, locale: Locale(identifier: "en_US_POSIX")), !value.isNaN else {
            return nil
        }
        return value
    }

    private static func amount(_ text: String) throws -> Decimal {
        guard let value = parseAmount(text) else { throw Failure.badAmount(text) }
        return value
    }

    // MARK: Making

    /// Copies `accounts` into a backup. Ordering is fixed (pots by position,
    /// transactions by date) so the same data always gives the same file.
    static func make(from accounts: [Account], exportedAt: Date = .now) -> BackupFile {
        BackupFile(
            format: format,
            version: currentVersion,
            exportedAt: exportedAt,
            accounts: accounts.map { backup(of: $0) }
        )
    }

    private static func backup(of account: Account) -> BackupAccount {
        let pots: [Pot] = account.pots.sorted { lhs, rhs in
            lhs.sortOrder != rhs.sortOrder ? lhs.sortOrder < rhs.sortOrder : lhs.createdAt < rhs.createdAt
        }
        let transactions: [Transaction] = account.transactions.sorted {
            ($0.date, $0.createdAt) < ($1.date, $1.createdAt)
        }
        return BackupAccount(
            id: account.id,
            name: account.name,
            bankName: account.bankName,
            icon: account.icon,
            colorHex: account.colorHex,
            initialBalance: amountString(account.initialBalance),
            createdAt: account.createdAt,
            pots: pots.map { backup(of: $0) },
            transactions: transactions.map { backup(of: $0) }
        )
    }

    private static func backup(of pot: Pot) -> BackupPot {
        BackupPot(
            id: pot.id,
            name: pot.name,
            targetAmount: amountString(pot.targetAmount),
            icon: pot.icon,
            colorHex: pot.colorHex,
            createdAt: pot.createdAt,
            isArchived: pot.isArchived,
            sortOrder: pot.sortOrder,
            targetDate: pot.targetDate,
            note: pot.note
        )
    }

    private static func backup(of transaction: Transaction) -> BackupTransaction {
        var allocations: [BackupAllocation] = []
        for allocation in transaction.allocations {
            guard let pot = allocation.pot else { continue }
            allocations.append(BackupAllocation(
                id: allocation.id,
                potID: pot.id,
                amount: amountString(allocation.amount)
            ))
        }
        allocations.sort { $0.potID.uuidString < $1.potID.uuidString }

        return BackupTransaction(
            id: transaction.id,
            kind: transaction.kind,
            amount: amountString(transaction.amount),
            note: transaction.note,
            date: transaction.date,
            createdAt: transaction.createdAt,
            relatedPotID: transaction.relatedPot?.id,
            allocations: allocations
        )
    }

    static func encode(_ file: BackupFile) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(file)
    }

    /// Writes the backup to a temporary file and returns its URL.
    static func writeFile(for accounts: [Account], named name: String = "Tabung-Backup.json") throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        try encode(make(from: accounts)).write(to: url, options: .atomic)
        return url
    }

    // MARK: Reading

    /// Decodes and checks a backup. Nothing is changed in the app.
    static func read(_ data: Data) throws -> BackupFile {
        let file: BackupFile
        do {
            file = try JSONDecoder().decode(BackupFile.self, from: data)
        } catch {
            throw Failure.notABackup
        }
        guard file.format == format else { throw Failure.notABackup }
        guard file.version <= currentVersion else { throw Failure.newerVersion(file.version) }
        try validate(file)
        return file
    }

    /// Checks the file is usable: readable amounts, unique ids, and pots that
    /// exist. It does not insist the books balance; a backup of damaged data
    /// should still be restorable, and Settings → Check my data will say
    /// what is wrong with it.
    static func validate(_ file: BackupFile) throws {
        var accountIDs = Set<UUID>()
        var potIDs = Set<UUID>()
        var transactionIDs = Set<UUID>()
        var allocationIDs = Set<UUID>()

        for account in file.accounts {
            guard accountIDs.insert(account.id).inserted else { throw Failure.duplicateID }
            _ = try amount(account.initialBalance)

            var potsHere = Set<UUID>()
            for pot in account.pots {
                guard potIDs.insert(pot.id).inserted else { throw Failure.duplicateID }
                potsHere.insert(pot.id)
                _ = try amount(pot.targetAmount)
            }

            for transaction in account.transactions {
                guard transactionIDs.insert(transaction.id).inserted else { throw Failure.duplicateID }
                _ = try amount(transaction.amount)
                if let related = transaction.relatedPotID, !potsHere.contains(related) {
                    throw Failure.unknownPot
                }
                for allocation in transaction.allocations {
                    guard allocationIDs.insert(allocation.id).inserted else { throw Failure.duplicateID }
                    _ = try amount(allocation.amount)
                    guard potsHere.contains(allocation.potID) else { throw Failure.unknownPot }
                }
            }
        }
    }

    // MARK: Restoring

    /// Replaces everything in `context` with the contents of `file`.
    ///
    /// The file is fully checked before anything is deleted. The old data is
    /// deleted and saved first because inserting rows with ids that still
    /// exist would otherwise be merged into them instead of replacing them.
    static func restore(_ file: BackupFile, into context: ModelContext) throws {
        try validate(file)
        do {
            try SeedData.deleteEverything(in: context)
            try context.save()

            for backup in file.accounts {
                try insert(backup, into: context)
            }
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }

    private static func insert(_ backup: BackupAccount, into context: ModelContext) throws {
        let account = Account(
            name: backup.name,
            bankName: backup.bankName,
            icon: backup.icon,
            colorHex: backup.colorHex,
            initialBalance: try amount(backup.initialBalance)
        )
        account.id = backup.id
        account.createdAt = backup.createdAt

        var potsByID: [UUID: Pot] = [:]
        for potBackup in backup.pots {
            let pot = Pot(
                name: potBackup.name,
                targetAmount: try amount(potBackup.targetAmount),
                icon: potBackup.icon,
                colorHex: potBackup.colorHex
            )
            pot.id = potBackup.id
            pot.createdAt = potBackup.createdAt
            pot.isArchived = potBackup.isArchived
            pot.sortOrder = potBackup.sortOrder
            pot.targetDate = potBackup.targetDate
            pot.note = potBackup.note
            potsByID[pot.id] = pot
        }
        account.pots = backup.pots.compactMap { potsByID[$0.id] }
        context.insert(account)

        for transactionBackup in backup.transactions {
            let transaction = Transaction(
                kind: transactionBackup.kind,
                amount: try amount(transactionBackup.amount),
                note: transactionBackup.note,
                date: transactionBackup.date
            )
            transaction.id = transactionBackup.id
            transaction.createdAt = transactionBackup.createdAt
            transaction.account = account
            if let related = transactionBackup.relatedPotID {
                transaction.relatedPot = potsByID[related]
            }

            for allocationBackup in transactionBackup.allocations {
                guard let pot = potsByID[allocationBackup.potID] else { throw Failure.unknownPot }
                let allocation = Allocation(amount: try amount(allocationBackup.amount), pot: pot)
                allocation.id = allocationBackup.id
                allocation.transaction = transaction
                transaction.allocations.append(allocation)
                context.insert(allocation)
            }

            context.insert(transaction)
        }
    }
}
