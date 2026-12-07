import Foundation

/// Builds the CSV that Settings → "Export transactions" shares.
///
/// Free-text cells (notes, account and pot names) are neutralised against
/// spreadsheet formula injection: a cell that begins with `=`, `+`, `-`, `@`,
/// a tab or a carriage return would otherwise be run as a formula when the
/// file is opened in Excel, Numbers or Sheets.
enum TransactionCSV {
    static let header = ["Date", "Type", "Note", "Account", "Amount (RM)", "Allocation"]

    static func typeLabel(for kind: TransactionKind) -> String {
        switch kind {
        case .addMoney: return "Add money"
        case .spend: return "Spend"
        case .takeFromPot: return "Move out of pot"
        case .moveToPot: return "Move into pot"
        }
    }

    /// Prefixes a risky cell with an apostrophe so spreadsheets read it as text.
    static func safeText(_ text: String) -> String {
        guard let first = text.first, "=+-@\t\r".contains(first) else { return text }
        return "'" + text
    }

    /// Wraps a cell in quotes and doubles any quotes inside it.
    static func quote(_ cell: String) -> String {
        "\"" + cell.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }

    static func build(from transactions: [Transaction]) -> String {
        let dateFormatter = DateFormatter()
        dateFormatter.locale = Locale(identifier: "en_US_POSIX")
        dateFormatter.dateFormat = "yyyy-MM-dd"

        var lines = [header.map(quote).joined(separator: ",")]

        for transaction in transactions {
            let allocationText = transaction.allocations
                .compactMap { allocation -> String? in
                    guard let pot = allocation.pot else { return nil }
                    return "\(pot.name) \(Money.plain(allocation.amount))"
                }
                .joined(separator: "; ")

            let cells = [
                dateFormatter.string(from: transaction.date),
                typeLabel(for: transaction.kind),
                safeText(transaction.note),
                safeText(transaction.account?.name ?? ""),
                Money.plain(transaction.amount),
                safeText(allocationText)
            ]
            lines.append(cells.map(quote).joined(separator: ","))
        }

        return lines.joined(separator: "\n")
    }

    /// Writes the CSV to a temporary file and returns its URL.
    static func writeFile(for transactions: [Transaction], named name: String = "Tabung-Transactions.csv") throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        try build(from: transactions).write(to: url, atomically: true, encoding: .utf8)
        return url
    }
}
