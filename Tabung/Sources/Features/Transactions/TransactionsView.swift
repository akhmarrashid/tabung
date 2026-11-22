import SwiftUI
import SwiftData

/// Every transaction, newest first, grouped by day.
/// Tap a row to edit it; swipe left to edit or delete.
struct TransactionsView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Transaction.date, order: .reverse) private var transactions: [Transaction]

    @State private var editingTransaction: Transaction?
    @State private var pendingDelete: Transaction?
    @State private var deleteError: String?

    private var sections: [DaySection] {
        var groups: [Date: [Transaction]] = [:]
        for transaction in transactions {
            let day = Calendar.current.startOfDay(for: transaction.date)
            groups[day, default: []].append(transaction)
        }
        return groups
            .map { DaySection(date: $0.key, items: $0.value.sorted { $0.date > $1.date }) }
            .sorted { $0.date > $1.date }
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
                } else {
                    List {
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
            .sheet(item: $editingTransaction) { transaction in
                TransactionEntryView(editing: transaction)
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
