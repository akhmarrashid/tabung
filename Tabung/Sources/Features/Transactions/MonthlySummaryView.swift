import SwiftUI
import Charts

/// Money in, spent, net and saved into pots for each month, newest first,
/// with a chart of money in, spending and savings for the latest months.
struct MonthlySummaryView: View {
    let summaries: [MonthSummary]
    /// Every transaction, used to list each month's biggest spends.
    let transactions: [TransactionSnapshot]
    /// Pot names by id, to label each month's per-pot savings.
    let potNames: [UUID: String]
    @Environment(\.dismiss) private var dismiss
    @AppStorage(Money.monthlyBudgetKey) private var budgetText = ""

    /// How many months the chart shows.
    private let chartMonths = 6
    /// How many spend groups each month lists.
    private let topSpendCount = 3

    private var streak: Int {
        MoneyCalculator.savingsStreak(summaries, asOf: .now)
    }

    private var averages: MonthlyAverages? {
        MoneyCalculator.monthlyAverages(summaries, asOf: .now)
    }

    private var yearSummary: YearSummary? {
        MoneyCalculator.yearSummary(summaries, forYearOf: .now)
    }

    private var streakText: String {
        "Saving into pots: \(streak) \(streak == 1 ? "month" : "months") in a row"
    }

    var body: some View {
        NavigationStack {
            Group {
                if summaries.isEmpty {
                    ContentUnavailableView(
                        "No months yet",
                        systemImage: "calendar",
                        description: Text("Deposits, spending and savings will be summed up here by month.")
                    )
                } else {
                    List {
                        if streak > 0 {
                            Section {
                                Label(streakText, systemImage: "flame.fill")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.orange)
                            }
                        }

                        if let year = yearSummary {
                            Section {
                                HStack(alignment: .top) {
                                    figure("Money in", year.moneyIn)
                                    Spacer()
                                    figure("Spent", year.spent)
                                    Spacer()
                                    figure("Into pots", year.savedToPots, signed: true)
                                }
                                .accessibilityElement(children: .combine)
                            } header: {
                                Text("\(String(year.year)) so far")
                            } footer: {
                                Text("Over \(year.activeMonths) \(year.activeMonths == 1 ? "month" : "months") with activity this year.")
                            }
                        }

                        if let averages {
                            Section {
                                HStack(alignment: .top) {
                                    figure("Money in", averages.moneyIn)
                                    Spacer()
                                    figure("Spent", averages.spent)
                                    Spacer()
                                    figure("Into pots", averages.savedToPots, signed: true)
                                }
                                .accessibilityElement(children: .combine)
                            } header: {
                                Text("Average month")
                            } footer: {
                                Text("Over the last \(averages.basisMonths) complete \(averages.basisMonths == 1 ? "month" : "months"), not counting this one.")
                            }
                        }

                        Section {
                            chart
                                .frame(height: 190)
                                .padding(.vertical, 8)
                        } footer: {
                            Text("The last \(min(summaries.count, chartMonths)) months with activity. Moves between pots and Unallocated never leave the account, so they only count towards “Into pots”.")
                        }

                        Section {
                            ForEach(summaries, id: \.month) { summary in
                                monthRow(summary)
                            }
                        }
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

    // MARK: - Chart

    private struct ChartBar: Identifiable {
        let month: Date
        let series: String
        let amount: Double
        var id: String { "\(month.timeIntervalSince1970)-\(series)" }
    }

    /// Oldest to newest, two bars per month. Doubles are for drawing only;
    /// every figure shown as text still comes from the Decimal totals.
    private var bars: [ChartBar] {
        summaries.prefix(chartMonths).reversed().flatMap { summary in
            [
                ChartBar(month: summary.month, series: "Money in", amount: double(summary.moneyIn)),
                ChartBar(month: summary.month, series: "Spent", amount: double(summary.spent)),
                ChartBar(month: summary.month, series: "Saved to pots", amount: double(summary.savedToPots))
            ]
        }
    }

    private var chart: some View {
        Chart(bars) { bar in
            BarMark(
                x: .value("Month", bar.month, unit: .month),
                y: .value("Amount", bar.amount)
            )
            .foregroundStyle(by: .value("Type", bar.series))
            .position(by: .value("Type", bar.series))
        }
        .chartForegroundStyleScale(["Money in": Color.green, "Spent": Color.red, "Saved to pots": Color.blue])
        .chartXAxis {
            AxisMarks(values: .stride(by: .month)) { _ in
                AxisValueLabel(format: .dateTime.month(.abbreviated), centered: true)
            }
        }
        .chartLegend(position: .top, alignment: .leading)
        // The bars are only a picture of the month rows below. Read one
        // plain sentence per month instead of every bar on its own.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Chart of money in, spent and saved to pots")
        .accessibilityValue(chartSummary)
    }

    /// The charted months, oldest first, as spoken text.
    private var chartSummary: String {
        summaries.prefix(chartMonths).reversed().map { summary in
            "\(title(for: summary.month)): money in \(Money.format(summary.moneyIn)), spent \(Money.format(summary.spent)), saved to pots \(Money.format(summary.savedToPots))."
        }.joined(separator: " ")
    }

    private func double(_ amount: Decimal) -> Double {
        NSDecimalNumber(decimal: amount).doubleValue
    }

    // MARK: - Rows

    private func monthRow(_ summary: MonthSummary) -> some View {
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
            .accessibilityElement(children: .combine)
            HStack(alignment: .top) {
                figure("Money in", summary.moneyIn)
                Spacer()
                figure("Spent", summary.spent)
                Spacer()
                figure("Into pots", summary.savedToPots, signed: true)
            }
            .accessibilityElement(children: .combine)
            budgetRow(for: summary)
            savingsRate(for: summary)
            spendingChange(for: summary.month)
            potSavings(for: summary.month)
            topSpends(for: summary.month)
        }
        .padding(.vertical, 4)
    }

    /// Progress bar of the month's spending against the monthly budget,
    /// shown only when a budget is set in Settings.
    @ViewBuilder
    private func budgetRow(for summary: MonthSummary) -> some View {
        if let budget = Money.monthlyBudget(from: budgetText),
           let usage = MoneyCalculator.budgetUsage(spent: summary.spent, budget: budget) {
            VStack(alignment: .leading, spacing: 4) {
                ProgressView(value: usage.fraction)
                    .tint(usage.isOver ? .red : .blue)
                Text(usage.isOver
                     ? "\(Money.format(-usage.remaining)) over the \(Money.format(budget)) budget"
                     : "\(Money.format(usage.remaining)) left of the \(Money.format(budget)) budget")
                    .font(.caption)
                    .foregroundStyle(usage.isOver ? Color.red : Color.secondary)
                if let allowance = usage.dailyAllowance(forMonthOf: summary.month, asOf: .now) {
                    Text("About \(Money.format(allowance.perDay)) a day for the next \(allowance.daysLeft) \(allowance.daysLeft == 1 ? "day" : "days")")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .accessibilityElement(children: .combine)
        }
    }

    /// "Saved 40% of money in", shown only when something net went into pots.
    @ViewBuilder
    private func savingsRate(for summary: MonthSummary) -> some View {
        if let percent = summary.savingsRatePercent {
            Label("Saved \(percent)% of money in", systemImage: "banknote")
                .font(.caption)
                .foregroundStyle(.secondary)
                .accessibilityElement(children: .combine)
        }
    }

    /// "Spent RM 50.00 more than last month (+50%)", shown only when the
    /// month before also has a summary.
    @ViewBuilder
    private func spendingChange(for month: Date) -> some View {
        if let change = MoneyCalculator.spendingChange(in: summaries, forMonthOf: month) {
            Label(changeText(change), systemImage: change.difference > 0 ? "arrow.up.right" : "arrow.down.right")
                .font(.caption)
                .foregroundStyle(change.difference > 0 ? Color.red : change.difference < 0 ? Color.green : Color.secondary)
        }
    }

    private func changeText(_ change: SpendingChange) -> String {
        if change.difference == 0 { return "Spent the same as last month" }
        let amount = Money.format(abs(change.difference))
        let direction = change.difference > 0 ? "more" : "less"
        guard let percent = change.percent else { return "Spent \(amount) \(direction) than last month" }
        let sign = percent > 0 ? "+" : "−"
        return "Spent \(amount) \(direction) than last month (\(sign)\(abs(percent))%)"
    }

    @ViewBuilder
    private func potSavings(for month: Date) -> some View {
        let savings = MoneyCalculator.potSavings(transactions, inMonthOf: month)
        if !savings.isEmpty {
            VStack(alignment: .leading, spacing: 2) {
                Text("By pot").font(.caption).foregroundStyle(.secondary)
                ForEach(savings, id: \.potId) { saving in
                    HStack {
                        Text(potNames[saving.potId] ?? "Deleted pot")
                            .lineLimit(1)
                        Spacer()
                        Text(signed(saving.amount)).monospacedDigit()
                    }
                    .font(.subheadline)
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    @ViewBuilder
    private func topSpends(for month: Date) -> some View {
        let trends = MoneyCalculator.spendTrends(transactions, inMonthOf: month, limit: topSpendCount)
        if !trends.isEmpty {
            VStack(alignment: .leading, spacing: 2) {
                Text("Biggest spends").font(.caption).foregroundStyle(.secondary)
                ForEach(trends, id: \.group.note) { trend in
                    let group = trend.group
                    HStack {
                        Text(group.count > 1 ? "\(label(for: group)) ×\(group.count)" : label(for: group))
                            .lineLimit(1)
                        Spacer()
                        if trend.hasPrevious, trend.change != 0 {
                            Image(systemName: trend.change > 0 ? "arrow.up" : "arrow.down")
                                .font(.caption2)
                                .foregroundStyle(trend.change > 0 ? Color.red : Color.green)
                                .accessibilityLabel(trend.change > 0
                                    ? "\(Money.format(trend.change)) more than last month"
                                    : "\(Money.format(-trend.change)) less than last month")
                        }
                        Text(Money.format(group.total)).monospacedDigit()
                    }
                    .font(.subheadline)
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    private func label(for group: SpendGroup) -> String {
        group.note.isEmpty ? "No note" : group.note
    }

    private func figure(_ label: String, _ amount: Decimal, signed showSign: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.caption).foregroundStyle(.secondary)
            Text(showSign ? signed(amount) : Money.format(amount))
                .font(.subheadline)
                .monospacedDigit()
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
