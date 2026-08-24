import SwiftUI
import SwiftData

struct TransactionsView: View {
    @Query(sort: \Transaction.date, order: .reverse) private var transactions: [Transaction]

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
                                    TransactionRow(transaction: transaction)
                                }
                            } header: {
                                Text(section.title)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Transactions")
        }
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
