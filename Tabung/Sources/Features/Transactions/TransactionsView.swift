import SwiftUI
import SwiftData

/// Every transaction, newest first, grouped by day.
/// Search by note, pot or amount, and filter by kind or pot from the toolbar.
/// Tap a row to edit it; swipe left to edit or delete, or right to repeat
/// it today. Long-press for the same actions.
struct TransactionsView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Transaction.date, order: .reverse) private var transactions: [Transaction]
    @Query(sort: \Pot.name) private var pots: [Pot]

    @State private var filter = TransactionFilter()
    @State private var showingSummary = false
    @State private var showingCustomRange = false

    @State private var editingTransaction: Transaction?
    @State private var repeatingTransaction: Transaction?
    @State private var pendingDelete: Transaction?
    @State private var deleteError: String?

    private var sections: [DaySection] {
        var groups: [Date: [Transaction]] = [:]
        for transaction in filteredTransactions {
            let day = Calendar.current.startOfDay(for: transaction.date)
            groups[day, default: []].append(transaction)
        }
        return groups
            .map { DaySection(date: $0.key, items: $0.value.sorted { $0.date > $1.date }) }
            .sorted { $0.date > $1.date }
    }

    private var filteredTransactions: [Transaction] {
        guard filter.isActive else { return transactions }
        let potNames = Dictionary(pots.map { ($0.id, $0.name) }, uniquingKeysWith: { first, _ in first })
        return transactions.filter { filter.matches($0.snapshot, potNames: potNames) }
    }

    var body: some View {
        NavigationStack {
            Group {
                if transactions.isEmpty {
                    ContentUnavailableView(
                        "No transactions yet",
                        systemImage: "list.bullet.rectangle.portrait",
                        description: Text("Tap + on Savings to add your first deposit.")
                    )
                } else if filteredTransactions.isEmpty {
                    ContentUnavailableView {
                        Label("No matches", systemImage: "magnifyingglass")
                    } description: {
                        Text("No transactions match your search or filters.")
                    } actions: {
                        Button("Clear filters") { filter = TransactionFilter() }
                    }
                } else {
                    List {
                        if filter.isActive {
                            totalsSection
                        }
                        ForEach(sections) { section in
                            Section {
                                ForEach(section.items) { transaction in
                                    row(for: transaction)
                                }
                            } header: {
                                Text(section.title)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Transactions")
            .searchable(text: $filter.query, prompt: "Note, pot or amount")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { summaryButton }
                ToolbarItem(placement: .topBarTrailing) { filterMenu }
            }
            .sheet(isPresented: $showingSummary) {
                MonthlySummaryView(
                    summaries: MoneyCalculator.monthlySummaries(transactions.map(\.snapshot)),
                    transactions: transactions.map(\.snapshot),
                    potNames: Dictionary(pots.map { ($0.id, $0.name) }, uniquingKeysWith: { first, _ in first })
                )
            }
            .sheet(isPresented: $showingCustomRange) {
                DateRangePickerView(initial: filter.dateRange) { filter.dateRange = $0 }
            }
            .sheet(item: $editingTransaction) { transaction in
                TransactionEntryView(editing: transaction)
            }
            .sheet(item: $repeatingTransaction) { transaction in
                TransactionEntryView(repeating: transaction)
            }
            .confirmationDialog(
                "Delete this transaction?",
                isPresented: pendingDeleteBinding,
                titleVisibility: .visible,
                presenting: pendingDelete
            ) { transaction in
                Button("Delete", role: .destructive) { delete(transaction) }
                Button("Cancel", role: .cancel) {}
            } message: { transaction in
                Text("\(transaction.note.isEmpty ? "This transaction" : transaction.note) · \(Money.format(transaction.amount)). Pot and account balances will be recalculated.")
            }
            .alert("Can't delete", isPresented: deleteErrorBinding) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(deleteError ?? "")
            }
        }
    }

    /// Totals for what the search and filters currently show, so "how much
    /// did I spend on coffee last month?" is answered at the top of the list.
    private var totalsSection: some View {
        let totals = MoneyCalculator.filterTotals(filteredTransactions.map(\.snapshot))
        return Section {
            VStack(alignment: .leading, spacing: 4) {
                Text("\(totals.count) \(totals.count == 1 ? "transaction" : "transactions")")
                    .font(.subheadline.weight(.semibold))
                if totals.moneyIn > 0 {
                    LabeledContent("Money in", value: Money.format(totals.moneyIn))
                        .foregroundStyle(.green)
                }
                if totals.spent > 0 {
                    LabeledContent("Spent", value: Money.format(totals.spent))
                        .foregroundStyle(.red)
                }
            }
            .font(.subheadline)
            .monospacedDigit()
            .accessibilityElement(children: .combine)
        }
    }

    private var summaryButton: some View {
        Button {
            showingSummary = true
        } label: {
            Label("Monthly summary", systemImage: "calendar")
        }
        .disabled(transactions.isEmpty)
    }

    private var filterMenu: some View {
        Menu {
            Picker("Kind", selection: $filter.kind) {
                Text("All kinds").tag(TransactionKind?.none)
                ForEach(TransactionKind.allCases, id: \.self) { kind in
                    Text(kind.filterTitle).tag(TransactionKind?.some(kind))
                }
            }
            Picker("Pot", selection: $filter.potId) {
                Text("All pots").tag(UUID?.none)
                ForEach(pots) { pot in
                    Text(pot.isArchived ? "\(pot.name) (closed)" : pot.name)
                        .tag(UUID?.some(pot.id))
                }
            }
            Menu("Date") {
                dateOption("Any date", range: nil)
                dateOption("This month", range: .month(containing: .now))
                dateOption("Last month", range: .month(containing: .now, monthOffset: -1))
                Button {
                    showingCustomRange = true
                } label: {
                    Label("Custom range…", systemImage: "calendar.badge.clock")
                }
            }
            if filter.kind != nil || filter.potId != nil || filter.dateRange != nil {
                Button("Clear filters", role: .destructive) {
                    filter.kind = nil
                    filter.potId = nil
                    filter.dateRange = nil
                }
            }
        } label: {
            Label(
                "Filter",
                systemImage: filter.kind != nil || filter.potId != nil || filter.dateRange != nil
                    ? "line.3.horizontal.decrease.circle.fill"
                    : "line.3.horizontal.decrease.circle"
            )
        }
        .disabled(transactions.isEmpty)
    }

    private func dateOption(_ title: String, range: TransactionDateRange?) -> some View {
        Button {
            filter.dateRange = range
        } label: {
            if filter.dateRange == range {
                Label(title, systemImage: "checkmark")
            } else {
                Text(title)
            }
        }
    }

    private func row(for transaction: Transaction) -> some View {
        Button {
            editingTransaction = transaction
        } label: {
            TransactionRow(transaction: transaction)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // No `role: .destructive` here: that removes the row straight away,
        // before the user has confirmed (or the deletion has been refused).
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            Button {
                pendingDelete = transaction
            } label: {
                Label("Delete", systemImage: "trash")
            }
            .tint(.red)

            Button {
                editingTransaction = transaction
            } label: {
                Label("Edit", systemImage: "pencil")
            }
            .tint(.blue)
        }
        .swipeActions(edge: .leading) {
            if EntryKind.canRepeat(transaction) {
                Button {
                    repeatingTransaction = transaction
                } label: {
                    Label("Repeat", systemImage: "arrow.clockwise")
                }
                .tint(.green)
            }
        }
        .contextMenu {
            Button {
                editingTransaction = transaction
            } label: {
                Label("Edit", systemImage: "pencil")
            }
            if EntryKind.canRepeat(transaction) {
                Button {
                    repeatingTransaction = transaction
                } label: {
                    Label("Repeat today", systemImage: "arrow.clockwise")
                }
            }
            Button(role: .destructive) {
                pendingDelete = transaction
            } label: {
                Label("Delete", systemImage: "trash")
            }
        }
    }

    private func delete(_ transaction: Transaction) {
        do {
            try TransactionEditing.delete(transaction, in: context)
        } catch {
            deleteError = error.localizedDescription
        }
    }

    private var pendingDeleteBinding: Binding<Bool> {
        Binding(
            get: { pendingDelete != nil },
            set: { if !$0 { pendingDelete = nil } }
        )
    }

    private var deleteErrorBinding: Binding<Bool> {
        Binding(
            get: { deleteError != nil },
            set: { if !$0 { deleteError = nil } }
        )
    }
}

private struct DaySection: Identifiable {
    let date: Date
    let items: [Transaction]
    var id: Date { date }

    var title: String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return "Today" }
        if calendar.isDateInYesterday(date) { return "Yesterday" }
        let formatter = DateFormatter()
        formatter.dateFormat = "EEEE, d MMM yyyy"
        return formatter.string(from: date)
    }
}

private extension TransactionKind {
    var filterTitle: String {
        switch self {
        case .addMoney: "Money added"
        case .spend: "Spending"
        case .takeFromPot: "Moved out of pot"
        case .moveToPot: "Moved into pot"
        }
    }
}

/// Pick the first and last day to show in the Transactions list.
private struct DateRangePickerView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var start: Date
    @State private var end: Date
    let onApply: (TransactionDateRange) -> Void

    init(initial: TransactionDateRange?, onApply: @escaping (TransactionDateRange) -> Void) {
        let range = initial ?? .month(containing: .now)
        _start = State(initialValue: range.start)
        _end = State(initialValue: range.end)
        self.onApply = onApply
    }

    var body: some View {
        NavigationStack {
            Form {
                DatePicker("From", selection: $start, displayedComponents: .date)
                DatePicker("To", selection: $end, in: start..., displayedComponents: .date)
            }
            .navigationTitle("Date range")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Apply") {
                        onApply(TransactionDateRange(start: start, end: end))
                        dismiss()
                    }
                }
            }
        }
        .presentationDetents([.medium])
    }
}
