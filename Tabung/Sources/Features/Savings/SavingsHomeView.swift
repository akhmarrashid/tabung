import SwiftUI
import SwiftData

/// Home screen: overall savings progress, then one section per account
/// showing each pot with its progress ring, plus the Unallocated amount.
struct SavingsHomeView: View {
    @Query(sort: \Account.createdAt) private var accounts: [Account]
    @State private var activeEntry: EntryKind?
    @State private var entryAccountID: UUID?
    @State private var entryPotID: UUID?
    @State private var entryAmount: Decimal?

    private var totalSaved: Decimal {
        accounts.reduce(Decimal.zero) { $0 + $1.totalInPots }
    }

    private var totalTarget: Decimal {
        accounts.flatMap(\.activePots).reduce(Decimal.zero) { $0 + $1.targetAmount }
    }

    private var heroProgress: Double {
        guard totalTarget > 0 else { return 0 }
        return Double(truncating: (totalSaved / totalTarget) as NSNumber)
    }

    var body: some View {
        NavigationStack {
            Group {
                if accounts.isEmpty {
                    ContentUnavailableView(
                        "No savings yet",
                        systemImage: "tray",
                        description: Text("Tap + to add money and start splitting it into pots.")
                    )
                } else {
                    List {
                        heroSection
                        ForEach(accounts) { account in
                            Section {
                                ForEach(account.activePots) { pot in
                                    PotRow(pot: pot)
                                        .swipeActions(edge: .leading) {
                                            if pot.suggestedTopUp > 0 {
                                                Button { topUp(pot) } label: {
                                                    Label("Top up", systemImage: "arrow.right.circle.fill")
                                                }
                                                .tint(pot.themeColor)
                                            }
                                        }
                                        .contextMenu {
                                            if pot.suggestedTopUp > 0 {
                                                Button { topUp(pot) } label: {
                                                    Label("Top up to target", systemImage: "arrow.right.circle")
                                                }
                                            }
                                        }
                                }
                                unallocatedRow(for: account)
                            } header: {
                                accountHeader(for: account)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Savings")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    addMenu
                }
            }
            .sheet(item: $activeEntry) { kind in
                TransactionEntryView(
                    kind: kind,
                    preselectedAccountID: entryAccountID,
                    preselectedPotID: entryPotID,
                    suggestedAmount: entryAmount
                )
            }
        }
    }

    private var addMenu: some View {
        Menu {
            ForEach(EntryKind.allCases) { kind in
                Button {
                    entryAccountID = nil
                    entryPotID = nil
                    entryAmount = nil
                    activeEntry = kind
                } label: {
                    Label(kind.title, systemImage: kind.symbol)
                }
            }
        } label: {
            Label("Add", systemImage: "plus")
        }
    }

    /// Opens Move Into Pot for `pot` with the amount it still needs.
    private func topUp(_ pot: Pot) {
        entryAccountID = pot.account?.id
        entryPotID = pot.id
        entryAmount = pot.suggestedTopUp
        activeEntry = .moveToPot
    }

    private var heroSection: some View {
        Section {
            HStack(spacing: 18) {
                ProgressRing(progress: heroProgress, color: .accentColor, lineWidth: 10)
                    .frame(width: 78, height: 78)
                VStack(alignment: .leading, spacing: 5) {
                    Text("Total Saved")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Text(Money.format(totalSaved))
                        .font(.system(size: 30, weight: .bold, design: .rounded))
                        .monospacedDigit()
                    Text("of \(Money.format(totalTarget)) target")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }
            .padding(.vertical, 10)
        }
    }

    private func accountHeader(for account: Account) -> some View {
        HStack(spacing: 8) {
            Image(systemName: account.icon)
                .foregroundStyle(Color(hex: account.colorHex))
            VStack(alignment: .leading, spacing: 1) {
                Text(account.name).font(.headline)
                Text("\(account.bankName.isEmpty ? "Account" : account.bankName) · Balance \(Money.format(account.balance))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func unallocatedRow(for account: Account) -> some View {
        Button {
            entryAccountID = account.id
            entryPotID = nil
            entryAmount = nil
            activeEntry = .addUnallocated
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "circle.dashed")
                    .foregroundStyle(.secondary)
                    .frame(width: 42, height: 42)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Unallocated").font(.subheadline.weight(.semibold))
                    Text("Available to spend").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Text(Money.format(account.unallocated))
                    .font(.subheadline.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            .padding(.vertical, 3)
        }
        .buttonStyle(.plain)
    }
}
