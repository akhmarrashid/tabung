import SwiftUI

/// Money in, spent and net for each month, newest first.
struct MonthlySummaryView: View {
    let summaries: [MonthSummary]
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                if summaries.isEmpty {
                    ContentUnavailableView(
                        "No months yet",
                        systemImage: "calendar",
                        description: Text("Deposits and spending will be summed up here by month.")
                    )
                } else {
                    List(summaries, id: \.month) { summary in
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text(title(for: summary.month))
                                    .font(.headline)
                                Spacer()
                                Text(signed(summary.net))
                                    .font(.headline)
                                    .monospacedDigit()
                                    .foregroundStyle(summary.net < 0 ? Color.red : Color.green)
                            }
                            HStack {
                                figure("Money in", summary.moneyIn)
                                Spacer()
                                figure("Spent", summary.spent)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
            .navigationTitle("Monthly Summary")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private func figure(_ label: String, _ amount: Decimal) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.caption).foregroundStyle(.secondary)
            Text(Money.format(amount)).font(.subheadline).monospacedDigit()
        }
    }

    private func signed(_ amount: Decimal) -> String {
        amount > 0 ? "+" + Money.format(amount) : Money.format(amount)
    }

    private func title(for month: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMMM yyyy"
        return formatter.string(from: month)
    }
}
