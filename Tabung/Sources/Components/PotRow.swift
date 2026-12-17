import SwiftUI

/// The main savings-pot card used on the Savings home screen.
struct PotRow: View {
    let pot: Pot
    @AppStorage(Money.hideBalancesKey) private var hideBalances = false

    private func money(_ value: Decimal) -> String {
        Money.display(value, hidden: hideBalances)
    }

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(pot.themeColor.opacity(0.14))
                Image(systemName: pot.icon)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(pot.themeColor)
            }
            .frame(width: 42, height: 42)

            VStack(alignment: .leading, spacing: 3) {
                Text(pot.name)
                    .font(.body.weight(.semibold))
                Text(pot.isComplete
                     ? "Target reached 🎉"
                     : "\(hideBalances ? Money.hiddenPlaceholder : Money.plain(pot.targetAmount)) target")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if !pot.isComplete, pot.targetAmount > 0 {
                    Text(paceText)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                    if let deadlineText {
                        Text(deadlineText)
                            .font(.caption2)
                            .foregroundStyle(pot.isOverdue ? Color.red : Color.secondary)
                            .monospacedDigit()
                    }
                    if let behindText {
                        Label(behindText, systemImage: "exclamationmark.triangle.fill")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.orange)
                            .monospacedDigit()
                    }
                }
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 3) {
                Text(money(pot.currentAmount))
                    .font(.subheadline.weight(.semibold))
                    .monospacedDigit()
                Text("\(Int(pot.targetProgress * 100))%")
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }

            ProgressRing(progress: pot.targetProgress, color: pot.themeColor, lineWidth: 6)
                .frame(width: 38, height: 38)
        }
        .padding(.vertical, 3)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(pot.name)
        .accessibilityValue(spokenSummary)
    }

    /// One VoiceOver sentence for the whole row, so the ring, percentage and
    /// secondary lines aren't read as separate fragments.
    private var spokenSummary: String {
        var parts = ["\(money(pot.currentAmount)) saved"]
        if pot.isComplete {
            parts.append("target reached")
        } else if pot.targetAmount > 0 {
            parts.append("\(Int(pot.targetProgress * 100)) percent of \(money(pot.targetAmount)) target")
            parts.append(paceText)
            if let deadlineText { parts.append(deadlineText) }
            if let behindText { parts.append(behindText) }
        }
        return parts.joined(separator: ", ")
    }

    /// e.g. "Need RM 1,500.00/mo by Dec 2027", or "Deadline passed".
    private var deadlineText: String? {
        guard let targetDate = pot.targetDate else { return nil }
        let when = targetDate.formatted(.dateTime.month(.abbreviated).year())
        if pot.isOverdue { return "Deadline passed (\(when))" }
        guard let monthly = pot.requiredMonthly() else { return nil }
        var text = "Need \(money(monthly))/mo by \(when)"
        if let days = MoneyCalculator.daysLeftIfSoon(targetDate, asOf: .now) {
            text += " · \(days) \(days == 1 ? "day" : "days") left"
        }
        return text
    }

    /// e.g. "Behind by RM 200.00/mo": the pot has a target date and has been
    /// gaining less each month than it needs to finish in time.
    private var behindText: String? {
        guard !pot.isComplete, !pot.isOverdue,
              let gap = MoneyCalculator.monthlyShortfall(
                requiredMonthly: pot.requiredMonthly(),
                recentMonthly: pot.pace().monthlyRate
              )
        else { return nil }
        return "Behind by \(money(gap))/mo"
    }

    /// e.g. "RM 47,900.00 to go · ~24 mo at RM 2,000.00/mo".
    private var paceText: String {
        let pace = pot.pace()
        let toGo = "\(money(pace.remaining)) to go"
        guard let months = pace.monthsToTarget, months > 0 else { return toGo }
        return "\(toGo) · ~\(months) mo at \(money(pace.monthlyRate))/mo"
    }
}
