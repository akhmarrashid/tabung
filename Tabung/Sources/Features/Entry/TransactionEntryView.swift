import SwiftUI
import SwiftData

/// The heart of the app: record money movements.
///
/// For "Add Money" the user types the deposit amount and then splits it
/// across pots — e.g. RM800 → Car RM400, House RM400. Anything not
/// assigned stays in Unallocated.
/// "Add to Unallocated" skips the splitter entirely and sends the whole
/// deposit straight to Unallocated.
struct TransactionEntryView: View {
    let kind: EntryKind
    private let preselectedAccountID: UUID?

    init(kind: EntryKind, preselectedAccountID: UUID? = nil) {
        self.kind = kind
        self.preselectedAccountID = preselectedAccountID
    }

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @Query(sort: \Account.createdAt) private var accounts: [Account]

    @State private var amountText = ""
    @State private var date = Date()
    @State private var note = ""
    @State private var selectedAccountID: UUID?
    @State private var selectedPotID: UUID?
    @State private var splitTexts: [UUID: String] = [:]
    @State private var alertMessage: String?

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

                Section(kind.needsPot ? "Details" : "From account") {
                    Picker("Account", selection: $selectedAccountID) {
                        ForEach(accounts) { account in
                            Text(account.name).tag(account.id as UUID?)
                        }
                    }
                    if kind.needsPot {
                        Picker(kind == .takeFromPot ? "From pot" : "To pot", selection: $selectedPotID) {
                            ForEach(currentAccountPots) { pot in
                                Text(pot.name).tag(pot.id as UUID?)
                            }
                        }
                    }
                    DatePicker("Date", selection: $date, displayedComponents: .date)
                    TextField("Note", text: $note)
                }

                if kind.allocatesToPots && !currentAccountPots.isEmpty {
                    Section {
                        ForEach(currentAccountPots) { pot in
                            splitRow(for: pot)
                        }
                        unallocatedRow
                    } header: {
                        HStack {
                            Text("Allocate to pots")
                            Spacer()
                            Button("Even split") { applyEvenSplit() }
                                .font(.caption.weight(.semibold))
                        }
                    }
                }
            }
            .navigationTitle(kind.title)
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
                Text(alertMessage ?? "")
            }
            .onAppear(perform: setDefaults)
        }
        .presentationDragIndicator(.visible)
    }

    // MARK: - Derived state

    private var currentAccount: Account? {
        guard let selectedAccountID else { return accounts.first }
        return accounts.first { $0.id == selectedAccountID } ?? accounts.first
    }

    private var currentAccountPots: [Pot] {
        guard let account = currentAccount else { return [] }
        return account.pots.sorted { $0.createdAt < $1.createdAt }
    }

    private var currentPot: Pot? {
        guard let selectedPotID else { return currentAccountPots.first }
        return currentAccountPots.first { $0.id == selectedPotID } ?? currentAccountPots.first
    }

    private var parsedAmount: Decimal? {
        Money.parse(amountText)
    }

    private var totalSplit: Decimal {
        currentAccountPots.reduce(Decimal.zero) { partial, pot in
            partial + (splitAmount(for: pot) ?? 0)
        }
    }

    private var remainder: Decimal? {
        guard let amount = parsedAmount else { return nil }
        return amount - totalSplit
    }

    private var canSave: Bool {
        guard let amount = parsedAmount, amount > 0 else { return false }
        switch kind {
        case .addMoney:
            return remainder.map { $0 >= 0 } ?? false
        case .addUnallocated:
            return true
        case .spend:
            return true
        case .takeFromPot:
            guard let pot = currentPot, amount <= pot.currentAmount else { return false }
            return true
        case .moveToPot:
            guard let account = currentAccount, amount <= account.unallocated else { return false }
            return true
        }
    }

    private var alertBinding: Binding<Bool> {
        Binding(
            get: { alertMessage != nil },
            set: { if !$0 { alertMessage = nil } }
        )
    }

    // MARK: - Actions

    private func setDefaults() {
        if selectedAccountID == nil { selectedAccountID = preselectedAccountID ?? accounts.first?.id }
        if selectedPotID == nil, !currentAccountPots.isEmpty {
            selectedPotID = currentAccountPots.first?.id
        }
        for pot in currentAccountPots where splitTexts[pot.id] == nil {
            splitTexts[pot.id] = ""
        }
    }

    private func splitAmount(for pot: Pot) -> Decimal? {
        guard let text = splitTexts[pot.id], !text.isEmpty else { return nil }
        return Money.parse(text)
    }

    private func splitRow(for pot: Pot) -> some View {
        HStack(spacing: 12) {
            Image(systemName: pot.icon)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(pot.themeColor)
                .frame(width: 30, height: 30)
                .background(pot.themeColor.opacity(0.14), in: RoundedRectangle(cornerRadius: 8))
            Text(pot.name)
            Spacer()
            TextField("0.00", text: binding(for: pot))
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .frame(width: 110)
        }
    }

    private var unallocatedRow: some View {
        HStack {
            Text("Unallocated")
                .foregroundStyle(.secondary)
            Spacer()
            if let remainder {
                Text(Money.format(remainder))
                    .fontWeight(.semibold)
                    .monospacedDigit()
                    .foregroundStyle(remainder >= 0 ? Color.secondary : Color.red)
            }
        }
    }

    private func binding(for pot: Pot) -> Binding<String> {
        Binding(
            get: { splitTexts[pot.id] ?? "" },
            set: { splitTexts[pot.id] = $0 }
        )
    }

    private func applyEvenSplit() {
        guard let amount = parsedAmount, amount > 0 else { return }
        let values = Money.evenSplit(amount, across: currentAccountPots.count)
        for (index, pot) in currentAccountPots.enumerated() {
            if index < values.count {
                splitTexts[pot.id] = Money.plain(values[index])
            }
        }
    }

    private func save() {
        guard let amount = parsedAmount, amount > 0 else { return }
        guard let account = currentAccount else { return }

        if kind.needsPot {
            guard let pot = currentPot else { return }
            if kind == .takeFromPot, amount > pot.currentAmount {
                alertMessage = "There's only \(Money.format(pot.currentAmount)) in \(pot.name)."
                return
            }
            if kind == .moveToPot, amount > account.unallocated {
                alertMessage = "There's only \(Money.format(account.unallocated)) unallocated."
                return
            }
        }

        let transaction = Transaction(kind: kind.transactionKind, amount: amount, note: note, date: date)
        transaction.account = account

        if kind.needsPot {
            transaction.relatedPot = currentPot
        }

        if kind.allocatesToPots {
            for pot in currentAccountPots {
                guard let potAmount = splitAmount(for: pot), potAmount > 0 else { continue }
                let allocation = Allocation(amount: potAmount, pot: pot)
                allocation.transaction = transaction
                transaction.allocations.append(allocation)
                context.insert(allocation)
            }
        }

        context.insert(transaction)
        try? context.save()
        dismiss()
    }
}
