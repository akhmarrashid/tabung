import SwiftUI
import SwiftData
import UIKit

/// Creates a new account, or edits `account` when one is given.
///
/// Changing the starting balance goes through `AccountEditing`, which refuses
/// a value that would push Unallocated below zero.
struct AccountEditorView: View {
    let account: Account?

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var bankName = ""
    @State private var initialBalanceText = ""
    @State private var icon = "building.columns.fill"
    @State private var colorHex = "#1A73E8"
    @State private var showingDeleteConfirmation = false
    /// Worked out when Delete is tapped, so nothing reads the account after it's gone.
    @State private var deleteMessage = ""
    @State private var errorMessage: String?

    init(account: Account? = nil) {
        self.account = account
        if let account {
            _name = State(initialValue: account.name)
            _bankName = State(initialValue: account.bankName)
            _initialBalanceText = State(initialValue: Money.plain(account.initialBalance))
            _icon = State(initialValue: account.icon)
            _colorHex = State(initialValue: account.colorHex)
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Account") {
                    TextField("Name", text: $name)
                    TextField("Bank", text: $bankName)
                    HStack {
                        Text("Starting balance")
                        Spacer()
                        TextField("0.00", text: $initialBalanceText)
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
                if account != nil {
                    Section {
                        Button("Delete Account", role: .destructive) {
                            deleteMessage = makeDeleteMessage()
                            showingDeleteConfirmation = true
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
            }
            .navigationTitle(account == nil ? "New Account" : "Edit Account")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty || parsedBalance == nil)
                }
            }
            .confirmationDialog(
                "Delete \(name)?",
                isPresented: $showingDeleteConfirmation,
                titleVisibility: .visible
            ) {
                Button("Delete", role: .destructive) { deleteAccount() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text(deleteMessage)
            }
            .alert("Can't save", isPresented: errorBinding) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
        }
    }

    /// The typed starting balance; an empty field means RM 0.00.
    /// `nil` when the text isn't a number.
    private var parsedBalance: Decimal? {
        initialBalanceText.trimmingCharacters(in: .whitespaces).isEmpty ? 0 : Money.parse(initialBalanceText)
    }

    private func makeDeleteMessage() -> String {
        guard let account else { return "" }
        let pots = account.activePots.count
        let transactions = account.transactions.count
        let potText = pots == 1 ? "1 pot" : "\(pots) pots"
        let transactionText = transactions == 1 ? "1 transaction" : "\(transactions) transactions"
        return "This permanently deletes \(potText) and \(transactionText). It can't be undone."
    }

    private var errorBinding: Binding<Bool> {
        Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )
    }

    private var iconPicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                ForEach(Pickers.accountIcons, id: \.self) { iconName in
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
        guard let initialBalance = parsedBalance else { return }

        guard let account else {
            let newAccount = Account(
                name: name.trimmingCharacters(in: .whitespaces),
                bankName: bankName,
                icon: icon,
                colorHex: colorHex,
                initialBalance: initialBalance
            )
            context.insert(newAccount)
            try? context.save()
            dismiss()
            return
        }

        do {
            try AccountEditing.update(
                account,
                name: name,
                bankName: bankName,
                icon: icon,
                colorHex: colorHex,
                initialBalance: initialBalance,
                in: context
            )
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func deleteAccount() {
        guard let account else { return }
        do {
            try AccountEditing.delete(account, in: context)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
