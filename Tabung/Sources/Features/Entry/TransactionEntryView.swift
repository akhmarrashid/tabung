import SwiftUI
import SwiftData

/// The heart of the app: record money movements.
///
/// For "Add Money" the user types the deposit amount and then splits it
/// across pots — e.g. RM800 → Car RM400, House RM400. Anything not
/// assigned stays in Unallocated.
/// "Add to Unallocated" skips the splitter entirely and sends the whole
/// deposit straight to Unallocated.
///
/// The same form edits an existing transaction (`init(editing:)`): fields
/// are pre-filled, the account is locked, and saving goes through
/// `TransactionEditing`, which refuses changes that would break a balance.
///
/// `init(repeating:)` starts a new transaction pre-filled from an old one
/// (amount, note, account, pot and split), dated today.
struct TransactionEntryView: View {
    let kind: EntryKind
    private let preselectedAccountID: UUID?
    private let editing: Transaction?
    private let template: Transaction?
    private let preselectedPotID: UUID?
    private let suggestedAmount: Decimal?

    init(
        kind: EntryKind,
        preselectedAccountID: UUID? = nil,
        preselectedPotID: UUID? = nil,
        suggestedAmount: Decimal? = nil
    ) {
        self.kind = kind
        self.preselectedAccountID = preselectedAccountID
        self.preselectedPotID = preselectedPotID
        self.suggestedAmount = suggestedAmount
        self.editing = nil
        self.template = nil
    }

    init(editing transaction: Transaction) {
        self.kind = EntryKind(transaction: transaction)
        self.preselectedAccountID = transaction.account?.id
        self.preselectedPotID = nil
        self.suggestedAmount = nil
        self.editing = transaction
        self.template = nil
    }

    init(repeating transaction: Transaction) {
        self.kind = EntryKind(repeating: transaction)
        self.preselectedAccountID = transaction.account?.id
        self.preselectedPotID = nil
        self.suggestedAmount = nil
        self.editing = nil
        self.template = transaction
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
    @State private var alertTitle = "Can't save"
    @State private var alertMessage: String?
    @State private var didPrefill = false
    @State private var didApplySuggestion = false
    @State private var showingDeleteConfirmation = false

    private var isEditing: Bool { editing != nil }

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
                    Picker("Account", selection: $selectedAccountID) {
                        ForEach(accounts) { account in
                            Text(account.name).tag(account.id as UUID?)
                        }
                    }
                    .disabled(isEditing)
                    if kind.needsPot {
                        Picker(kind.takesFromPot ? "From pot" : "To pot", selection: $selectedPotID) {
                            ForEach(currentAccountPots) { pot in
                                Text(potLabel(pot)).tag(pot.id as UUID?)
                            }
                        }
                    }
                    DatePicker("Date", selection: $date, displayedComponents: .date)
                    TextField("Note", text: $note)
                    if !currentNoteSuggestions.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(currentNoteSuggestions, id: \.self) { suggestion in
                                    Button(suggestion) { note = suggestion }
                                        .buttonStyle(.bordered)
                                        .buttonBorderShape(.capsule)
                                        .controlSize(.small)
                                }
                            }
                        }
                    }
                } header: {
                    Text(kind.needsPot ? "Details" : "From account")
                } footer: {
                    if kind == .spendFromPot, let pot = currentPot {
                        Text("The money comes out of \(pot.name) (\(Money.format(pot.currentAmount)) saved). Unallocated stays the same.")
                    }
                }

                if kind.allocatesToPots && !currentAccountPots.isEmpty {
                    Section {
                        ForEach(currentAccountPots) { pot in
                            splitRow(for: pot)
                        }
                        unallocatedRow
                    } header: {
                        HStack(spacing: 14) {
                            Text("Allocate to pots")
                            Spacer()
                            if lastSplitDeposit != nil {
                                Button("Last split") { applyLastSplit() }
                                    .font(.caption.weight(.semibold))
                                    .buttonStyle(.borderless)
                            }
                            if !isEditing && hasDeadlineNeeds {
                                Button("On track") { applyDeadlineSplit() }
                                    .font(.caption.weight(.semibold))
                                    .buttonStyle(.borderless)
                            }
                            Button("Even split") { applyEvenSplit() }
                                .font(.caption.weight(.semibold))
                                .buttonStyle(.borderless)
                        }
                    } footer: {
                        VStack(alignment: .leading, spacing: 4) {
                            if let lastSplitDeposit {
                                Text("Last split copies \(lastSplitDescription(lastSplitDeposit)).")
                            }
                            if !isEditing && hasDeadlineNeeds {
                                Text("On track gives each pot with a target date the monthly amount it needs, in list order while the money lasts.")
                            }
                        }
                    }
                }

                if isEditing {
                    Section {
                        Button("Delete Transaction", role: .destructive) {
                            showingDeleteConfirmation = true
                        }
                        .frame(maxWidth: .infinity)
                    } footer: {
                        Text("To change the type or account, delete this and add a new one.")
                    }
                }
            }
            .navigationTitle(isEditing ? kind.editTitle : kind.title)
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
            .confirmationDialog(
                "Delete this transaction?",
                isPresented: $showingDeleteConfirmation,
                titleVisibility: .visible
            ) {
                Button("Delete", role: .destructive) { deleteEditing() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Pot and account balances will be recalculated.")
            }
            .alert(alertTitle, isPresented: alertBinding) {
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

    /// Active pots, plus any deleted pot the transaction being edited
    /// already uses, so its existing split or pot still shows up. In the
    /// order chosen in the Accounts tab, like everywhere else.
    private var currentAccountPots: [Pot] {
        guard let account = currentAccount else { return [] }
        return account.pots
            .filter { !$0.isArchived || isUsedByEditing($0) }
            .sorted {
                $0.sortOrder != $1.sortOrder ? $0.sortOrder < $1.sortOrder : $0.createdAt < $1.createdAt
            }
    }

    /// Past spend notes to tap instead of typing, for new spends only.
    private var currentNoteSuggestions: [String] {
        guard !isEditing, kind == .spend || kind == .spendFromPot,
              let account = currentAccount else { return [] }
        return MoneyCalculator.noteSuggestions(
            account.transactions.map(\.snapshot), matching: note
        )
    }

    private func isUsedByEditing(_ pot: Pot) -> Bool {
        guard let editing else { return false }
        return editing.relatedPot?.id == pot.id || editing.allocations.contains { $0.pot?.id == pot.id }
    }

    private func potLabel(_ pot: Pot) -> String {
        pot.isArchived ? "\(pot.name) (deleted)" : pot.name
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
        // When editing, the current balances still include the original
        // transaction, so the live checks below would double-count it.
        // `TransactionEditing` validates the edit properly on save.
        if isEditing {
            return kind.allocatesToPots ? (remainder.map { $0 >= 0 } ?? false) : true
        }
        switch kind {
        case .addMoney:
            return remainder.map { $0 >= 0 } ?? false
        case .addUnallocated:
            return true
        case .spend:
            guard let account = currentAccount, amount <= account.unallocated else { return false }
            return true
        case .spendFromPot, .takeFromPot:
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
        prefillFromEditing()
        prefillFromTemplate()
        if selectedAccountID == nil { selectedAccountID = preselectedAccountID ?? accounts.first?.id }
        if !didApplySuggestion {
            didApplySuggestion = true
            if selectedPotID == nil, let preselectedPotID,
               currentAccountPots.contains(where: { $0.id == preselectedPotID }) {
                selectedPotID = preselectedPotID
            }
            if amountText.isEmpty, let suggestedAmount, suggestedAmount > 0 {
                amountText = Money.plain(suggestedAmount)
            }
        }
        if selectedPotID == nil, !currentAccountPots.isEmpty {
            selectedPotID = currentAccountPots.first?.id
        }
        for pot in currentAccountPots where splitTexts[pot.id] == nil {
            splitTexts[pot.id] = ""
        }
    }

    /// Copies the transaction being edited into the form, once.
    private func prefillFromEditing() {
        guard let editing, !didPrefill else { return }
        didPrefill = true
        amountText = Money.plain(editing.amount)
        date = editing.date
        note = editing.note
        selectedAccountID = editing.account?.id
        selectedPotID = editing.relatedPot?.id
        for allocation in editing.allocations {
            guard let pot = allocation.pot else { continue }
            splitTexts[pot.id] = Money.plain(allocation.amount)
        }
    }

    /// Copies the transaction being repeated into the form, once. The date
    /// stays today, and deleted pots are left out.
    private func prefillFromTemplate() {
        guard let template, !didPrefill else { return }
        didPrefill = true
        amountText = Money.plain(template.amount)
        note = template.note
        selectedAccountID = template.account?.id
        if let pot = template.relatedPot, !pot.isArchived {
            selectedPotID = pot.id
        }
        for allocation in template.allocations {
            guard let pot = allocation.pot, !pot.isArchived else { continue }
            splitTexts[pot.id] = Money.plain(allocation.amount)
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
            Text(potLabel(pot))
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

    /// The deposit "Last split" copies, if this account has one.
    private var lastSplitDeposit: Transaction? {
        guard kind.allocatesToPots else { return nil }
        return currentAccount?.lastSplitDeposit(excluding: editing?.id)
    }

    /// e.g. "Salary (RM 8,000.00): Car RM 2,000.00, House RM 2,000.00".
    private func lastSplitDescription(_ deposit: Transaction) -> String {
        let name = deposit.note.isEmpty ? "the last deposit" : deposit.note
        let parts = deposit.allocations.compactMap { allocation -> String? in
            guard let pot = allocation.pot, !pot.isArchived, allocation.amount > 0 else { return nil }
            return "\(pot.name) \(Money.format(allocation.amount))"
        }
        return "\(name) (\(Money.format(deposit.amount))): \(parts.joined(separator: ", "))"
    }

    /// Fills the split from the last deposit, fitted to the amount typed.
    /// With no amount typed yet, the last deposit's amount is used too.
    private func applyLastSplit() {
        guard let deposit = lastSplitDeposit else { return }
        if (parsedAmount ?? 0) <= 0 {
            amountText = Money.plain(deposit.amount)
        }
        guard let amount = parsedAmount, amount > 0 else { return }

        let activeIDs = Set(currentAccountPots.filter { !$0.isArchived }.map(\.id))
        let previous = deposit.snapshot.allocations.filter { activeIDs.contains($0.potId) }
        let split = MoneyCalculator.repeatSplit(previous, of: deposit.amount, for: amount)

        // Deleted pots keep whatever the transaction being edited gave them.
        for pot in currentAccountPots where !pot.isArchived {
            splitTexts[pot.id] = ""
        }
        for item in split {
            splitTexts[item.potId] = Money.plain(item.amount)
        }
    }

    /// Each active pot's monthly need to hit its target date, in list order.
    private var deadlineNeeds: [AllocationItem] {
        currentAccountPots.filter { !$0.isArchived }.compactMap { pot in
            guard let monthly = pot.requiredMonthly() else { return nil }
            return AllocationItem(potId: pot.id, amount: monthly)
        }
    }

    private var hasDeadlineNeeds: Bool { !deadlineNeeds.isEmpty }

    /// Fills the split with what each pot with a target date needs this month.
    private func applyDeadlineSplit() {
        guard let amount = parsedAmount, amount > 0 else { return }
        let split = MoneyCalculator.deadlineSplit(needs: deadlineNeeds, for: amount)
        for pot in currentAccountPots where !pot.isArchived {
            splitTexts[pot.id] = ""
        }
        for item in split {
            splitTexts[item.potId] = Money.plain(item.amount)
        }
    }

    private func applyEvenSplit() {
        guard let amount = parsedAmount, amount > 0 else { return }
        let pots = currentAccountPots.filter { !$0.isArchived }
        let values = Money.evenSplit(amount, across: pots.count)
        for (index, pot) in pots.enumerated() {
            if index < values.count {
                splitTexts[pot.id] = Money.plain(values[index])
            }
        }
    }

    private func save() {
        guard let amount = parsedAmount, amount > 0 else { return }
        if let editing {
            saveEdit(editing, amount: amount)
            return
        }
        guard let account = currentAccount else { return }

        if kind == .spend, amount > account.unallocated {
            alertMessage = "There's only \(Money.format(account.unallocated)) unallocated to spend."
            return
        }

        if kind.needsPot {
            guard let pot = currentPot else { return }
            if kind.takesFromPot, amount > pot.currentAmount {
                alertMessage = "There's only \(Money.format(pot.currentAmount)) in \(pot.name)."
                return
            }
            if kind == .moveToPot, amount > account.unallocated {
                alertMessage = "There's only \(Money.format(account.unallocated)) unallocated."
                return
            }
            if kind == .spendFromPot {
                spendFromPot(pot, amount: amount)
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

    /// Spend From Pot is saved as two transactions through `PotSpending`.
    private func spendFromPot(_ pot: Pot, amount: Decimal) {
        do {
            try PotSpending.spend(amount, from: pot, note: note, date: date, in: context)
            dismiss()
        } catch {
            alertTitle = "Can't save"
            alertMessage = error.localizedDescription
        }
    }

    private func saveEdit(_ transaction: Transaction, amount: Decimal) {
        let splits: [(pot: Pot, amount: Decimal)] = currentAccountPots.compactMap { pot in
            guard let potAmount = splitAmount(for: pot), potAmount > 0 else { return nil }
            return (pot, potAmount)
        }
        do {
            try TransactionEditing.update(
                transaction,
                amount: amount,
                date: date,
                note: note,
                pot: kind.needsPot ? currentPot : nil,
                allocations: kind.allocatesToPots ? splits : [],
                in: context
            )
            dismiss()
        } catch {
            alertTitle = "Can't save"
            alertMessage = error.localizedDescription
        }
    }

    private func deleteEditing() {
        guard let editing else { return }
        do {
            try TransactionEditing.delete(editing, in: context)
            dismiss()
        } catch {
            alertTitle = "Can't delete"
            alertMessage = error.localizedDescription
        }
    }
}
