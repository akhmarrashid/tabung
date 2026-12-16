import SwiftUI
import SwiftData

struct AccountsView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Account.createdAt) private var accounts: [Account]
    @State private var showingNewAccount = false
    @State private var editingAccount: Account?
    @State private var newPotForAccount: Account?
    @State private var editingPot: Pot?
    @State private var reconcilingAccount: Account?
    @State private var activeEntry: EntryKind?
    @State private var entryAccountID: UUID?

    @AppStorage(Money.hideBalancesKey) private var hideBalances = false

    private func money(_ value: Decimal) -> String {
        Money.display(value, hidden: hideBalances)
    }

    var body: some View {
        NavigationStack {
            Group {
                if accounts.isEmpty {
                    ContentUnavailableView(
                        "No accounts",
                        systemImage: "creditcard",
                        description: Text("Add your bank account to get started.")
                    )
                } else {
                    List {
                        ForEach(accounts) { account in
                            Section {
                                Button {
                                    editingAccount = account
                                } label: {
                                    accountCard(account)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                ForEach(account.activePots) { pot in
                                    potRow(pot)
                                }
                                .onMove { source, destination in
                                    PotOrdering.move(in: account, from: source, to: destination, context: context)
                                }
                                unallocatedRow(account)
                                Button {
                                    newPotForAccount = account
                                } label: {
                                    Label("New pot", systemImage: "plus.circle")
                                }
                                Button {
                                    reconcilingAccount = account
                                } label: {
                                    Label("Match bank balance", systemImage: "checkmark.circle")
                                }
                            } header: {
                                Text(account.name)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Accounts")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    if accounts.contains(where: { $0.activePots.count > 1 }) {
                        EditButton()
                    }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showingNewAccount = true
                    } label: {
                        Label("New account", systemImage: "plus")
                    }
                }
            }
            .sheet(isPresented: $showingNewAccount) {
                AccountEditorView()
            }
            .sheet(item: $editingAccount) { account in
                AccountEditorView(account: account)
            }
            .sheet(item: $newPotForAccount) { account in
                PotEditorView(account: account)
            }
            .sheet(item: $editingPot) { pot in
                if let account = pot.account {
                    PotEditorView(account: account, pot: pot)
                }
            }
            .sheet(item: $activeEntry) { kind in
                TransactionEntryView(kind: kind, preselectedAccountID: entryAccountID)
            }
            .sheet(item: $reconcilingAccount) { account in
                ReconcileView(account: account)
            }
        }
    }

    private func accountCard(_ account: Account) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: account.icon)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Color(hex: account.colorHex))
                    .frame(width: 36, height: 36)
                    .background(Color(hex: account.colorHex).opacity(0.14), in: RoundedRectangle(cornerRadius: 9))
                VStack(alignment: .leading, spacing: 1) {
                    Text(account.bankName.isEmpty ? account.name : account.bankName)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Text(account.name).font(.subheadline.weight(.semibold))
                }
                Spacer()
                Text(money(account.balance))
                    .font(.headline)
                    .monospacedDigit()
            }
            HStack(spacing: 12) {
                Label(potCountText(for: account), systemImage: "tray.full.fill")
                Spacer()
                Text("Unallocated \(money(account.unallocated))")
                    .foregroundStyle(.secondary)
            }
            .font(.caption)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(account.name)
        .accessibilityValue(spokenSummary(of: account))
    }

    private func spokenSummary(of account: Account) -> String {
        var parts: [String] = []
        if !account.bankName.isEmpty { parts.append(account.bankName) }
        parts.append("balance " + money(account.balance))
        parts.append(potCountText(for: account))
        parts.append(money(account.unallocated) + " unallocated")
        return parts.joined(separator: ", ")
    }

    /// "1 pot" or "3 pots", never "1 pots".
    private func potCountText(for account: Account) -> String {
        let count = account.activePots.count
        return "\(count) \(count == 1 ? "pot" : "pots")"
    }

    private func potRow(_ pot: Pot) -> some View {
        Button {
            editingPot = pot
        } label: {
            potRowContent(pot)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(pot.name)
        .accessibilityValue(
            pot.targetAmount > 0
                ? "\(money(pot.currentAmount)) saved, \(Int(pot.targetProgress * 100)) percent of target"
                : "\(money(pot.currentAmount)) saved"
        )
        .accessibilityHint("Edits this pot")
        .accessibilityAddTraits(.isButton)
    }

    private func potRowContent(_ pot: Pot) -> some View {
        HStack(spacing: 12) {
            Image(systemName: pot.icon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(pot.themeColor)
                .frame(width: 30, height: 30)
                .background(pot.themeColor.opacity(0.14), in: RoundedRectangle(cornerRadius: 8))
            Text(pot.name).font(.subheadline)
            Spacer()
            ProgressRing(progress: pot.targetProgress, color: pot.themeColor, lineWidth: 5)
                .frame(width: 26, height: 26)
            Text(money(pot.currentAmount))
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
        }
    }

    private func unallocatedRow(_ account: Account) -> some View {
        Button {
            entryAccountID = account.id
            activeEntry = .addUnallocated
        } label: {
            HStack {
                Text("Unallocated").foregroundStyle(.secondary)
                Spacer()
                Text(money(account.unallocated))
                    .font(.subheadline.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Unallocated")
        .accessibilityValue(money(account.unallocated))
        .accessibilityHint("Adds money to Unallocated")
        .accessibilityAddTraits(.isButton)
    }
}
