import SwiftUI

/// The main savings-pot card used on the Savings home screen.
struct PotRow: View {
    let pot: Pot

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
                     : "\(Money.plain(pot.targetAmount)) target")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 3) {
                Text(Money.format(pot.currentAmount))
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
    }
}
