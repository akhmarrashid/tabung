import SwiftUI

/// One row in the Transactions list, with the native iOS green/red
/// money-in / money-out colouring and a per-kind icon.
struct TransactionRow: View {
    let transaction: Transaction
    @AppStorage(Money.hideBalancesKey) private var hideBalances = false

    private func money(_ value: Decimal) -> String {
        Money.display(value, hidden: hideBalances)
    }

    private func plainMoney(_ value: Decimal) -> String {
        hideBalances ? Money.hiddenPlaceholder : Money.plain(value)
    }

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 36, height: 36)
                .background(tint.gradient, in: Circle())

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.body.weight(.medium))
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Text(amountText)
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(amountColor)
        }
        .padding(.vertical, 3)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(spokenSummary)
    }

    /// Spoken form of the row; the visual "+" / "−" signs and arrows are
    /// replaced with words so VoiceOver doesn't read them as symbols.
    private var spokenSummary: String {
        let amount = money(transaction.amount)
        let verb: String
        switch transaction.kind {
        case .addMoney: verb = "Added \(amount)"
        case .spend: verb = "Spent \(amount)"
        case .takeFromPot: verb = "Moved \(amount)"
        case .moveToPot: verb = "Moved \(amount)"
        }
        let detail = subtitle
            .replacingOccurrences(of: "→", with: "to")
            .replacingOccurrences(of: "+", with: "plus ")
            .replacingOccurrences(of: "  ·  ", with: ", ")
        return "\(verb). \(detail)"
    }

    private var symbol: String {
        switch transaction.kind {
        case .addMoney: "arrow.down.circle.fill"
        case .spend: "arrow.up.circle.fill"
        case .takeFromPot: "arrow.left.arrow.right.circle.fill"
        case .moveToPot: "arrow.right.circle.fill"
        }
    }

    private var tint: Color {
        switch transaction.kind {
        case .addMoney: .green
        case .spend: .red
        case .takeFromPot: .indigo
        case .moveToPot: .teal
        }
    }

    private var title: String {
        if !transaction.note.isEmpty { return transaction.note }
        switch transaction.kind {
        case .addMoney: return "Money added"
        case .spend: return "Spending"
        case .takeFromPot: return "Moved out of pot"
        case .moveToPot: return "Moved into pot"
        }
    }

    private var subtitle: String {
        switch transaction.kind {
        case .addMoney:
            let parts = transaction.allocations.compactMap { allocation -> String? in
                guard let pot = allocation.pot else { return nil }
                return "\(pot.name) +\(plainMoney(allocation.amount))"
            }
            let allocatedSum = transaction.allocations.reduce(Decimal.zero) { $0 + $1.amount }
            var text = parts.joined(separator: "  ·  ")
            if transaction.amount > allocatedSum {
                let unallocated = transaction.amount - allocatedSum
                if !text.isEmpty { text += "  ·  " }
                text += "Unallocated +\(plainMoney(unallocated))"
            }
            return text.isEmpty ? "All to Unallocated" : text
        case .spend:
            return "From Unallocated"
        case .takeFromPot:
            return "From \(transaction.relatedPot?.name ?? "pot") → Unallocated"
        case .moveToPot:
            return "From Unallocated → \(transaction.relatedPot?.name ?? "pot")"
        }
    }

    private var amountText: String {
        switch transaction.kind {
        case .addMoney: "+\(money(transaction.amount))"
        case .spend: "−\(money(transaction.amount))"
        case .takeFromPot, .moveToPot: money(transaction.amount)
        }
    }

    private var amountColor: Color {
        switch transaction.kind {
        case .addMoney: .green
        case .spend: .red
        case .takeFromPot, .moveToPot: .secondary
        }
    }
}
