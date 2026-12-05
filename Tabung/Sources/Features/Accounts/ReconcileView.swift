import SwiftUI
import SwiftData

/// Sheet for matching an account to the balance the bank app shows.
/// Saving adds one "Balance adjustment" transaction through
/// `AccountReconciling`; nothing is overwritten.
struct ReconcileView: View {
    let account: Account

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @State private var bankText = ""
    @State private var date = Date()
    @State private var errorMessage: String?

    private var bankBalance: Decimal? { Money.parse(bankText) }

    private var adjustment: BalanceAdjustment? {
        guard let bankBalance else { return nil }
        return MoneyCalculator.balanceAdjustment(from: account.balance, to: bankBalance)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    LabeledContent("In Tabung") {
                        Text(Money.format(account.balance))
                            .monospacedDigit()
                    }
                    HStack {
                        Text("In your bank")
                        Spacer()
                        TextField("0.00", text: $bankText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 140)
                    }
                    DatePicker("Date", selection: $date, displayedComponents: .date)
                } header: {
                    Text(account.name)
                } footer: {
                    Text(explanation)
                }
            }
            .navigationTitle("Match Bank Balance")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(adjustment == nil)
                }
            }
            .alert("Can't match", isPresented: alertBinding) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
        }
        .presentationDragIndicator(.visible)
    }

    private var explanation: String {
        guard bankBalance != nil else {
            return "Type the balance your bank app shows. Tabung adds one transaction for the difference, so your history stays complete."
        }
        guard let adjustment else {
            return "Tabung already matches your bank."
        }
        if adjustment.kind == .addMoney {
            return "Your bank has \(Money.format(adjustment.amount)) more. It will be added to Unallocated as “\(AccountReconciling.note)”."
        }
        return "Your bank has \(Money.format(adjustment.amount)) less. It will be recorded as spending from Unallocated (\(Money.format(account.unallocated)) available) as “\(AccountReconciling.note)”."
    }

    private var alertBinding: Binding<Bool> {
        Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )
    }

    private func save() {
        guard let bankBalance else { return }
        do {
            try AccountReconciling.match(account, bankBalance: bankBalance, date: date, in: context)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
