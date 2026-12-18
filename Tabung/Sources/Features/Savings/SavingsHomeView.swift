import SwiftUI
import SwiftData

/// Home screen: overall savings progress, then one section per account
/// showing each pot with its progress ring, plus the Unallocated amount.
struct SavingsHomeView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Account.createdAt) private var accounts: [Account]
    @AppStorage(Money.hideBalancesKey) private var hideBalances = false
    @AppStorage(Money.lowBalanceThresholdKey) private var lowBalanceText = ""
    @State private var activeEntry: EntryKind?
    @State private var entryAccountID: UUID?
    @State private var entryPotID: UUID?
    @State private var entryAmount: Decimal?
    @State private var transferRequest: TransferRequest?
    @State private var fundingAccount: Account?
    @State private var fundingError: String?

    /// Which account (and starting pot) the Move Between Pots sheet opens for.
    private struct TransferRequest: Identifiable {
        let account: Account
        let sourcePotID: UUID?
        var id: UUID { account.id }
    }

    private func money(_ value: Decimal) -> String {
        Money.display(value, hidden: hideBalances)
    }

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
                                    NavigationLink {
                                        PotDetailView(pot: pot)
                                    } label: {
                                        PotRow(pot: pot)
                                    }
                                    .swipeActions(edge: .leading) {
                                        if pot.suggestedTopUp > 0 {
                                            Button { topUp(pot) } label: {
                                                Label("Top up", systemImage: "arrow.right.circle.fill")
                                            }
                                            .tint(pot.themeColor)
                                        }
                                    }
                                    .swipeActions(edge: .trailing) {
                                        if account.activePots.count > 1 {
                                            Button { transfer(from: pot) } label: {
                                                Label("Move", systemImage: "arrow.left.arrow.right")
                                            }
                                            .tint(.indigo)
                                        }
                                    }
                                    .contextMenu {
                                        if pot.currentAmount > 0 {
                                            Button { spend(from: pot) } label: {
                                                Label("Spend from pot", systemImage: "cart.badge.minus")
                                            }
                                        }
                                        if account.activePots.count > 1 {
                                            Button { transfer(from: pot) } label: {
                                                Label("Move to another pot", systemImage: "arrow.left.arrow.right")
                                            }
                                        }
                                        if pot.suggestedTopUp > 0 {
                                            Button { topUp(pot) } label: {
                                                Label("Top up to target", systemImage: "arrow.right.circle")
                                            }
                                        }
                                    }
                                }
                                unallocatedRow(for: account)
                                if !PotFunding.plan(for: account).isEmpty {
                                    Button { fundingAccount = account } label: {
                                        Label("Fund pots with target dates", systemImage: "calendar.badge.plus")
                                            .font(.subheadline)
                                    }
                                }
                            } header: {
                                accountHeader(for: account)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Savings")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        hideBalances.toggle()
                    } label: {
                        Label(
                            hideBalances ? "Show balances" : "Hide balances",
                            systemImage: hideBalances ? "eye.slash" : "eye"
                        )
                    }
                }
                ToolbarItem(placement: .primaryAction) {
                    addMenu
                }
            }
            .confirmationDialog(
                fundingTitle,
                isPresented: Binding(
                    get: { fundingAccount != nil },
                    set: { if !$0 { fundingAccount = nil } }
                ),
                titleVisibility: .visible
            ) {
                Button("Move money into pots") { fundPots() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text(fundingMessage)
            }
            .alert("Can't fund pots", isPresented: Binding(
                get: { fundingError != nil },
                set: { if !$0 { fundingError = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(fundingError ?? "")
            }
            .sheet(item: $transferRequest) { request in
                PotTransferView(account: request.account, sourcePotID: request.sourcePotID)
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
            if let account = accounts.first(where: { $0.activePots.count > 1 }) {
                Button {
                    transferRequest = TransferRequest(account: account, sourcePotID: nil)
                } label: {
                    Label("Move Between Pots", systemImage: "arrow.left.arrow.right.circle.fill")
                }
            }
        } label: {
            Label("Add", systemImage: "plus")
        }
    }

    private var fundingTitle: String { "Fund pots with target dates?" }

    /// Lists what each pot would get from Unallocated.
    private var fundingMessage: String {
        guard let account = fundingAccount else { return "" }
        return PotFunding.plan(for: account)
            .map { "\($0.pot.name): \(money($0.amount))" }
            .joined(separator: "\n")
    }

    private func fundPots() {
        guard let account = fundingAccount else { return }
        fundingAccount = nil
        do {
            try PotFunding.fund(account, in: context)
        } catch {
            fundingError = error.localizedDescription
        }
    }

    private func transfer(from pot: Pot) {
        guard let account = pot.account else { return }
        transferRequest = TransferRequest(account: account, sourcePotID: pot.id)
    }

    /// Opens Spend From Pot with `pot` chosen.
    private func spend(from pot: Pot) {
        entryAccountID = pot.account?.id
        entryPotID = pot.id
        entryAmount = nil
        activeEntry = .spendFromPot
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
                    Text(money(totalSaved))
                        .font(.system(.title, design: .rounded, weight: .bold))
                        .monospacedDigit()
                    Text("of \(money(totalTarget)) target")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }
            .padding(.vertical, 10)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Total saved")
            .accessibilityValue("\(money(totalSaved)) of \(money(totalTarget)) target")
        }
    }

    private func accountHeader(for account: Account) -> some View {
        HStack(spacing: 8) {
            Image(systemName: account.icon)
                .foregroundStyle(Color(hex: account.colorHex))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(account.name).font(.headline)
                Text("\(account.bankName.isEmpty ? "Account" : account.bankName) · Balance \(money(account.balance))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    /// "Available to spend", plus how long it lasts once there is history.
    private func unallocatedCaption(for account: Account) -> String {
        guard !hideBalances, let runway = account.runway else { return "Available to spend" }
        let months = runway.months.formatted(.number.precision(.fractionLength(0...1)))
        return "Lasts about \(months) \(runway.months == 1 ? "month" : "months") at your usual spending"
    }

    /// True when the warning is on and Unallocated is below it. Never shown
    /// while balances are hidden.
    private func isLow(_ account: Account) -> Bool {
        guard !hideBalances, let threshold = Money.lowBalanceThreshold(from: lowBalanceText) else { return false }
        return MoneyCalculator.isLowBalance(unallocated: account.unallocated, threshold: threshold)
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
                    Text(unallocatedCaption(for: account)).font(.caption).foregroundStyle(.secondary)
                    if isLow(account) {
                        Label("Running low", systemImage: "exclamationmark.triangle.fill")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.orange)
                    }
                }
                Spacer()
                Text(money(account.unallocated))
                    .font(.subheadline.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(isLow(account) ? Color.orange : Color.secondary)
            }
            .padding(.vertical, 3)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Unallocated")
        .accessibilityValue(unallocatedSpokenValue(for: account))
        .accessibilityHint("Adds money to Unallocated")
    }

    /// One VoiceOver sentence for the Unallocated row: amount, caption and
    /// the low-balance warning.
    private func unallocatedSpokenValue(for account: Account) -> String {
        var parts = [money(account.unallocated), unallocatedCaption(for: account)]
        if isLow(account) { parts.append("running low") }
        return parts.joined(separator: ", ")
    }
}
