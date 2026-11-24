import SwiftUI
import SwiftData
import UIKit

/// Creates a new pot in `account`, or edits `pot` when one is given.
///
/// Only presentation fields (name, target, icon, colour) are editable here —
/// a pot's balance always comes from transaction history.
struct PotEditorView: View {
    let account: Account
    let pot: Pot?

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var targetText = ""
    @State private var icon = "star.fill"
    @State private var colorHex = "#FF9500"

    init(account: Account, pot: Pot? = nil) {
        self.account = account
        self.pot = pot
        if let pot {
            _name = State(initialValue: pot.name)
            _targetText = State(initialValue: pot.targetAmount > 0 ? Money.plain(pot.targetAmount) : "")
            _icon = State(initialValue: pot.icon)
            _colorHex = State(initialValue: pot.colorHex)
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Pot") {
                    TextField("Name", text: $name)
                    HStack {
                        Text("Target")
                        Spacer()
                        TextField("0.00", text: $targetText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 110)
                    }
                }
                Section("Icon") {
                    iconPicker
                }
                Section("Colour") {
                    colorPicker
                }
            }
            .navigationTitle(pot == nil ? "New Pot" : "Edit Pot")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }

    private var iconPicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                ForEach(Pickers.potIcons, id: \.self) { iconName in
                    Button {
                        icon = iconName
                    } label: {
                        Image(systemName: iconName)
                            .font(.system(size: 18, weight: .medium))
                            .frame(width: 42, height: 42)
                            .background(
                                icon == iconName ? Color(hex: colorHex).opacity(0.2) : Color(.secondarySystemBackground),
                                in: RoundedRectangle(cornerRadius: 10)
                            )
                            .foregroundStyle(icon == iconName ? Color(hex: colorHex) : Color.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.vertical, 4)
        }
    }

    private var colorPicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                ForEach(Pickers.colors, id: \.self) { hex in
                    Button {
                        colorHex = hex
                    } label: {
                        Circle()
                            .fill(Color(hex: hex))
                            .frame(width: 36, height: 36)
                            .overlay {
                                if colorHex == hex {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 14, weight: .bold))
                                        .foregroundStyle(.white)
                                }
                            }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.vertical, 4)
        }
    }

    private func save() {
        let trimmedName = name.trimmingCharacters(in: .whitespaces)
        let target = max(Money.parse(targetText) ?? 0, 0)
        if let pot {
            pot.name = trimmedName
            pot.targetAmount = target
            pot.icon = icon
            pot.colorHex = colorHex
        } else {
            let newPot = Pot(
                name: trimmedName,
                targetAmount: target,
                icon: icon,
                colorHex: colorHex
            )
            newPot.account = account
            context.insert(newPot)
        }
        try? context.save()
        dismiss()
    }
}
