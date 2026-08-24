import SwiftUI
import SwiftData
import UIKit

struct PotEditorView: View {
    let account: Account

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var targetText = ""
    @State private var icon = "star.fill"
    @State private var colorHex = "#FF9500"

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
            .navigationTitle("New Pot")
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
        let pot = Pot(
            name: name.trimmingCharacters(in: .whitespaces),
            targetAmount: Money.parse(targetText) ?? 0,
            icon: icon,
            colorHex: colorHex
        )
        pot.account = account
        context.insert(pot)
        try? context.save()
        dismiss()
    }
}
