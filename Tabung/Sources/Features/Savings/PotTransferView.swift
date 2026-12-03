import SwiftUI
import SwiftData

/// Sheet for moving money from one pot to another in the same account.
struct PotTransferView: View {
    let account: Account

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @State private var sourceID: UUID?
    @State private var destinationID: UUID?
    @State private var amountText = ""
    @State private var date = Date()
    @State private var note = ""
    @State private var errorMessage: String?

    init(account: Account, sourcePotID: UUID? = nil) {
        self.account = account
        let pots = account.activePots
        let source = pots.first { $0.id == sourcePotID } ?? pots.first
        let destination = pots.first { $0.id != source?.id }
        _sourceID = State(initialValue: source?.id)
        _destinationID = State(initialValue: destination?.id)
    }

    private var pots: [Pot] { account.activePots }
    private var source: Pot? { pots.first { $0.id == sourceID } }
    private var destination: Pot? { pots.first { $0.id == destinationID } }

    private var amount: Decimal? { Money.parse(amountText) }

    private var canSave: Bool {
        guard let amount, amount > 0, let source, let destination else { return false }
        return source.id != destination.id && amount <= source.currentAmount
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Amount") {
                    HStack(spacing: 8) {
                        Text("RM")
                            .font(.headline)
                            .foregroundStyle(.secondary)
                        TextField("0.00", text: $amountText)
                            .keyboardType(.decimalPad)
                            .font(.system(size: 28, weight: .semibold, design: .rounded))
                            .multilineTextAlignment(.trailing)
                    }
                    .padding(.vertical, 4)
                }

                Section {
                    Picker("From pot", selection: $sourceID) {
                        ForEach(pots) { pot in
                            Text(pot.name).tag(pot.id as UUID?)
                        }
                    }
                    Picker("To pot", selection: $destinationID) {
                        ForEach(pots) { pot in
                            Text(pot.name).tag(pot.id as UUID?)
                        }
                    }
                    DatePicker("Date", selection: $date, displayedComponents: .date)
                    TextField("Note", text: $note)
                } footer: {
                    if let source {
                        Text("\(source.name) has \(Money.format(source.currentAmount)).")
                    }
                }
            }
            .navigationTitle("Move Between Pots")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(!canSave)
                }
            }
            .alert("Can't save", isPresented: alertBinding) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
        }
        .presentationDragIndicator(.visible)
    }

    private var alertBinding: Binding<Bool> {
        Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )
    }

    private func save() {
        guard let amount, let source, let destination else { return }
        do {
            try PotTransfer.move(amount, from: source, to: destination, note: note, date: date, in: context)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
