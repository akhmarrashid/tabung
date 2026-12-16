import SwiftUI
import SwiftData

/// One pot up close: its card, quick ways to move money, and every
/// transaction that moved money into or out of it with the balance after it.
///
/// Opened by tapping a pot on the Savings screen. Tap a history row to edit
/// that transaction.
struct PotDetailView: View {
    let pot: Pot

    @State private var activeEntry: EntryKind?
    @State private var showingTransfer = false
    /// True while Move Out of Pot is open from "Release extra", so it opens
    /// with the extra amount filled in.
    @State private var releasingExcess = false
    @State private var editingTransaction: Transaction?

    @AppStorage(Money.hideBalancesKey) private var hideBalances = false

    private func money(_ value: Decimal) -> String {
        Money.display(value, hidden: hideBalances)
    }

    var body: some View {
        Group {
            // The pot can be deleted from the Accounts tab while this screen
            // is still open in the Savings tab.
            if pot.isDeleted || pot.modelContext == nil || pot.isArchived {
                ContentUnavailableView(
                    "Pot deleted",
                    systemImage: "tray",
                    description: Text("This pot no longer exists.")
                )
            } else {
                content
            }
        }
        .navigationBarTitleDisplayMode(.inline)
    }

    private var content: some View {
        List {
            Section {
                PotRow(pot: pot)
                if !pot.note.isEmpty {
                    Label(pot.note, systemImage: "note.text")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }

            if pot.isComplete {
                Section {
                    Label("Goal reached! \(pot.name) has hit its \(money(pot.targetAmount)) target.", systemImage: "trophy.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.green)
                        .accessibilityElement(children: .combine)
                    if pot.excessAmount > 0 {
                        Label("\(money(pot.excessAmount)) over target", systemImage: "arrow.up.right.circle")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            if let finish = projectedFinish {
                Section {
                    Label("At your recent pace: ~\(finish.formatted(.dateTime.month(.wide).year()))", systemImage: "calendar.badge.clock")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }

            if let best = bestMonth {
                Section {
                    Label("Best month: \(best.month.formatted(.dateTime.month(.wide).year())), +\(money(best.amount))", systemImage: "star.fill")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }

            if monthlyGains.contains(where: { $0.amount != 0 }) {
                Section("Last 6 months") {
                    gainsChart
                }
            }

            Section {
                actions
            }

            Section("History") {
                if rows.isEmpty {
                    Text("No money has moved into or out of this pot yet.")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(rows) { row in
                        Button {
                            editingTransaction = row.transaction
                        } label: {
                            historyRow(row)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .navigationTitle(pot.name)
        .sheet(item: $activeEntry, onDismiss: { releasingExcess = false }) { kind in
            TransactionEntryView(
                kind: kind,
                preselectedAccountID: pot.account?.id,
                preselectedPotID: pot.id,
                suggestedAmount: suggestedAmount(for: kind)
            )
        }
        .sheet(isPresented: $showingTransfer) {
            if let account = pot.account {
                PotTransferView(account: account, sourcePotID: pot.id)
            }
        }
        .sheet(item: $editingTransaction) { transaction in
            TransactionEntryView(editing: transaction)
        }
    }

    /// What to pre-fill in the entry sheet for `kind`.
    private func suggestedAmount(for kind: EntryKind) -> Decimal? {
        if kind == .moveToPot { return pot.suggestedTopUp }
        if kind == .takeFromPot && releasingExcess { return pot.excessAmount }
        return nil
    }

    /// When the pot should hit its target at its recent pace. Only for pots
    /// without a target date; those with one show their monthly need instead.
    private var projectedFinish: Date? {
        guard pot.targetDate == nil else { return nil }
        return pot.pace().projectedFinish(asOf: .now)
    }

    /// The month this pot gained the most.
    private var bestMonth: BestSavingMonth? {
        guard let account = pot.account else { return nil }
        return MoneyCalculator.bestSavingMonth(
            potId: pot.id, transactions: account.snapshot.transactions)
    }

    /// Net change of this pot in each of the last six months, oldest first.
    private var monthlyGains: [PotMonthlyGain] {
        guard let account = pot.account else { return [] }
        return MoneyCalculator.potMonthlyGains(
            potId: pot.id, transactions: account.snapshot.transactions, asOf: .now)
    }

    /// One bar per month: green up for a gain, red down for a net loss.
    private var gainsChart: some View {
        let gains = monthlyGains
        let largest = gains.map { abs($0.amount) }.max() ?? 0
        let barHeight: CGFloat = 60
        return HStack(alignment: .bottom, spacing: 8) {
            ForEach(gains, id: \.month) { gain in
                let fraction = largest > 0 ? NSDecimalNumber(decimal: abs(gain.amount) / largest).doubleValue : 0
                VStack(spacing: 4) {
                    Text(hideBalances ? "•" : Money.plain(gain.amount))
                        .font(.caption2)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    RoundedRectangle(cornerRadius: 3)
                        .fill(gain.amount < 0 ? Color.red : Color.green)
                        .frame(height: max(gain.amount == 0 ? 2 : 4, barHeight * fraction))
                        .frame(maxHeight: barHeight, alignment: .bottom)
                    Text(gain.month.formatted(.dateTime.month(.abbreviated)))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(gain.month.formatted(.dateTime.month(.wide).year()))
                .accessibilityValue(gain.amount < 0 ? "down \(money(-gain.amount))" : "up \(money(gain.amount))")
            }
        }
        .padding(.vertical, 4)
    }

    // MARK: - Actions

    @ViewBuilder
    private var actions: some View {
        Button {
            activeEntry = .spendFromPot
        } label: {
            Label("Spend from pot", systemImage: "cart.badge.minus")
        }
        .disabled(pot.currentAmount <= 0)

        if pot.suggestedTopUp > 0 {
            Button {
                activeEntry = .moveToPot
            } label: {
                Label("Top up to goal (\(money(pot.suggestedTopUp)))", systemImage: "target")
            }
        }

        Button {
            activeEntry = .moveToPot
        } label: {
            Label("Add from Unallocated", systemImage: "arrow.right.circle")
        }
        .disabled((pot.account?.unallocated ?? 0) <= 0)

        if pot.excessAmount > 0 {
            Button {
                releasingExcess = true
                activeEntry = .takeFromPot
            } label: {
                Label("Release extra (\(money(pot.excessAmount)))", systemImage: "arrow.uturn.left.circle")
            }
        }

        Button {
            releasingExcess = false
            activeEntry = .takeFromPot
        } label: {
            Label("Move out to Unallocated", systemImage: "arrow.left.circle")
        }
        .disabled(pot.currentAmount <= 0)

        if (pot.account?.activePots.count ?? 0) > 1 {
            Button {
                showingTransfer = true
            } label: {
                Label("Move to another pot", systemImage: "arrow.left.arrow.right")
            }
            .disabled(pot.currentAmount <= 0)
        }
    }

    // MARK: - History

    private struct HistoryRow: Identifiable {
        let entry: PotHistoryEntry
        let transaction: Transaction
        var id: UUID { entry.transactionId }
    }

    /// Newest first, each paired with its transaction so it can be edited.
    private var rows: [HistoryRow] {
        let transactions = pot.account?.transactions ?? []
        let byID = Dictionary(transactions.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return pot.history.compactMap { entry in
            byID[entry.transactionId].map { HistoryRow(entry: entry, transaction: $0) }
        }
    }

    private func historyRow(_ row: HistoryRow) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title(for: row.transaction))
                    .font(.body.weight(.medium))
                Text(row.entry.date.formatted(date: .abbreviated, time: .omitted))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 3) {
                Text(signed(row.entry.change))
                    .font(.subheadline.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(row.entry.change < 0 ? Color.red : Color.green)
                Text("Balance \(money(row.entry.balanceAfter))")
                    .font(.caption)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
    }

    private func title(for transaction: Transaction) -> String {
        if !transaction.note.isEmpty { return transaction.note }
        switch transaction.kind {
        case .addMoney: return "Deposit"
        case .spend: return "Spending"
        case .takeFromPot: return "Moved out"
        case .moveToPot: return "Moved in"
        }
    }

    /// "+RM 400.00" / "−RM 300.00".
    private func signed(_ amount: Decimal) -> String {
        amount < 0 ? "−" + money(-amount) : "+" + money(amount)
    }
}
