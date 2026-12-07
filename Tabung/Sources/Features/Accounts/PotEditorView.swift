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
    @State private var hasDeadline = false
    @State private var targetDate = Calendar.current.date(byAdding: .year, value: 1, to: .now) ?? .now
    @State private var note = ""
    @State private var icon = "star.fill"
    @State private var colorHex = "#FF9500"
    @State private var showingDeleteConfirmation = false
    @State private var deleteError: String?

    init(account: Account, pot: Pot? = nil) {
        self.account = account
        self.pot = pot
        if let pot {
            _name = State(initialValue: pot.name)
            _targetText = State(initialValue: pot.targetAmount > 0 ? Money.plain(pot.targetAmount) : "")
            _hasDeadline = State(initialValue: pot.targetDate != nil)
            if let date = pot.targetDate { _targetDate = State(initialValue: date) }
            _note = State(initialValue: pot.note)
            _icon = State(initialValue: pot.icon)
            _colorHex = State(initialValue: pot.colorHex)
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Pot") {
                    TextField("Name", text: $name)
                    TextField("Note (optional)", text: $note, axis: .vertical)
                        .lineLimit(1...3)
                    HStack {
                        Text("Target")
                        Spacer()
                        TextField("0.00", text: $targetText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 110)
                    }
                    Toggle("Target date", isOn: $hasDeadline)
                    if hasDeadline {
                        DatePicker("Save by", selection: $targetDate, displayedComponents: .date)
                    }
                }
                Section("Icon") {
                    iconPicker
                }
                Section("Colour") {
                    colorPicker
                }
                if pot != nil {
                    Section {
                        Button("Delete Pot", role: .destructive) {
                            showingDeleteConfirmation = true
                        }
                        .frame(maxWidth: .infinity)
                    }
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
            .confirmationDialog(
                "Delete \(pot?.name ?? "this pot")?",
                isPresented: $showingDeleteConfirmation,
                titleVisibility: .visible
            ) {
                Button("Delete", role: .destructive) { deletePot() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text(deleteMessage)
            }
            .alert("Can't delete", isPresented: deleteErrorBinding) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(deleteError ?? "")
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

    private var deleteMessage: String {
        let balance = pot?.currentAmount ?? 0
        guard balance > 0 else { return "Past transactions will keep showing this pot's name." }
        return "\(Money.format(balance)) will move back to Unallocated. Past transactions will keep showing this pot's name."
    }

    private var deleteErrorBinding: Binding<Bool> {
        Binding(
            get: { deleteError != nil },
            set: { if !$0 { deleteError = nil } }
        )
    }

    private func deletePot() {
        guard let pot else { return }
        do {
            try PotDeletion.delete(pot, in: context)
            dismiss()
        } catch {
            deleteError = error.localizedDescription
        }
    }

    private func save() {
        let trimmedName = name.trimmingCharacters(in: .whitespaces)
        let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
        let target = max(Money.parse(targetText) ?? 0, 0)
        if let pot {
            pot.name = trimmedName
            pot.note = trimmedNote
            pot.targetAmount = target
            pot.targetDate = hasDeadline ? targetDate : nil
            pot.icon = icon
            pot.colorHex = colorHex
        } else {
            let newPot = Pot(
                name: trimmedName,
                targetAmount: target,
                icon: icon,
                colorHex: colorHex
            )
            newPot.targetDate = hasDeadline ? targetDate : nil
            newPot.note = trimmedNote
            newPot.sortOrder = (account.pots.map(\.sortOrder).max() ?? -1) + 1
            newPot.account = account
            context.insert(newPot)
        }
        try? context.save()
        dismiss()
    }
}
