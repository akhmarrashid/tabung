import SwiftUI
import SwiftData

/// Settings → Data → Check my data: runs the ledger check on every account
/// and says in words what, if anything, looks wrong. Read-only.
struct DataCheckView: View {
    @Query(sort: \Account.createdAt) private var accounts: [Account]

    var body: some View {
        List {
            if accounts.isEmpty {
                ContentUnavailableView(
                    "No accounts",
                    systemImage: "checkmark.shield",
                    description: Text("Add an account and Tabung can check it.")
                )
            }
            ForEach(accounts) { account in
                let issues = account.ledgerIssues
                Section(account.name) {
                    if issues.isEmpty {
                        Label("All good", systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                            .accessibilityLabel("\(account.name): all good")
                    } else {
                        ForEach(Array(issues.enumerated()), id: \.offset) { _, issue in
                            Label(describe(issue, in: account), systemImage: "exclamationmark.triangle.fill")
                                .foregroundStyle(.orange)
                        }
                    }
                }
            }
            Section {
            } footer: {
                Text("Checks that no pot or Unallocated is below zero and that every transaction adds up. Nothing is changed.")
            }
        }
        .navigationTitle("Check my data")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func describe(_ issue: LedgerIssue, in account: Account) -> String {
        switch issue {
        case let .negativeBalance(.pot(id, balance)):
            let name = account.pots.first { $0.id == id }?.name ?? "A pot"
            return "\(name) is below zero (\(Money.format(balance)))."
        case let .negativeBalance(.unallocated(balance)):
            return "Unallocated is below zero (\(Money.format(balance)))."
        case let .nonPositiveAmount(id):
            return "\(label(id, in: account)) has an amount of zero or less."
        case let .allocationsExceedDeposit(id, deposit, allocated):
            return "\(label(id, in: account)) puts \(Money.format(allocated)) into pots but only brought in \(Money.format(deposit))."
        case let .nonPositiveAllocation(id):
            return "\(label(id, in: account)) has a pot share of zero or less."
        case let .unknownPot(id):
            return "\(label(id, in: account)) refers to a pot that can't be found."
        }
    }

    private func label(_ id: UUID, in account: Account) -> String {
        guard let transaction = account.transactions.first(where: { $0.id == id }) else {
            return "A transaction"
        }
        let day = transaction.date.formatted(date: .abbreviated, time: .omitted)
        let note = transaction.note.isEmpty ? "" : " “\(transaction.note)”"
        return "The transaction on \(day)\(note)"
    }
}
