import SwiftUI
import SwiftData

struct SettingsView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Transaction.date) private var transactions: [Transaction]
    @State private var showingResetConfirmation = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Currency") {
                    LabeledContent("Currency", value: "Malaysian Ringgit (RM)")
                }

                Section("Data") {
                    ShareLink(item: csvURL) {
                        Label("Export transactions (CSV)", systemImage: "square.and.arrow.up")
                    }
                    .disabled(transactions.isEmpty)

                    Button("Reset to demo data", role: .destructive) {
                        showingResetConfirmation = true
                    }
                }

                Section("About") {
                    LabeledContent("Version", value: "1.0")
                    Text("Tabung splits one bank balance into separate savings pots — so your Car and House savings stay separate, even inside a single account.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Settings")
            .confirmationDialog(
                "Reset all data?",
                isPresented: $showingResetConfirmation,
                titleVisibility: .visible
            ) {
                Button("Reset to demo data", role: .destructive) { reset() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This permanently deletes every account, pot and transaction.")
            }
        }
    }

    private var csvURL: URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("Tabung-Transactions.csv")
        try? buildCSV().write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    private func buildCSV() -> String {
        var rows: [[String]] = [["Date", "Type", "Note", "Account", "Amount (RM)", "Allocation"]]
        let dateFormatter = DateFormatter()
        dateFormatter.locale = Locale(identifier: "en_US_POSIX")
        dateFormatter.dateFormat = "yyyy-MM-dd"

        for transaction in transactions {
            let typeLabel: String
            switch transaction.kind {
            case .addMoney: typeLabel = "Add money"
            case .spend: typeLabel = "Spend"
            case .takeFromPot: typeLabel = "Move out of pot"
            case .moveToPot: typeLabel = "Move into pot"
            }

            let allocationText = transaction.allocations
                .compactMap { allocation -> String? in
                    guard let pot = allocation.pot else { return nil }
                    return "\(pot.name) \(Money.plain(allocation.amount))"
                }
                .joined(separator: "; ")

            rows.append([
                dateFormatter.string(from: transaction.date),
                typeLabel,
                transaction.note,
                transaction.account?.name ?? "",
                Money.plain(transaction.amount),
                allocationText
            ])
        }

        return rows
            .map { row in
                row.map { "\"\($0.replacingOccurrences(of: "\"", with: "\"\""))\"" }
                    .joined(separator: ",")
            }
            .joined(separator: "\n")
    }

    private func reset() {
        try? context.delete(model: Account.self)
        SeedData.insert(into: context)
        try? context.save()
    }
}
