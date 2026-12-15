import SwiftUI
import SwiftData

struct SettingsView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Transaction.date) private var transactions: [Transaction]
    @State private var showingResetConfirmation = false
    @AppStorage(AppLock.enabledKey) private var lockEnabled = false
    @AppStorage(Money.lowBalanceThresholdKey) private var lowBalanceText = ""
    @AppStorage(Money.monthlyBudgetKey) private var budgetText = ""
    @AppStorage(TopUpReminder.enabledKey) private var reminderEnabled = false
    @AppStorage(TopUpReminder.dayKey) private var reminderDay = TopUpReminderSchedule.defaultDay
    @State private var reminderDenied = false
    /// The exported file, rebuilt when this screen appears or the history
    /// changes, never while SwiftUI merely redraws the form.
    @State private var csvURL: URL?

    var body: some View {
        NavigationStack {
            Form {
                Section("Currency") {
                    LabeledContent("Currency", value: "Malaysian Ringgit (RM)")
                }

                Section {
                    Toggle("Lock with \(AppLock.methodName)", isOn: lockBinding)
                        .disabled(!AppLock.isAvailable)
                } header: {
                    Text("Privacy")
                } footer: {
                    Text(AppLock.isAvailable
                         ? "Asks for \(AppLock.methodName) or your passcode when you open Tabung or come back to it."
                         : "Set up Face ID, Touch ID or a passcode on this device to lock Tabung.")
                }

                Section {
                    HStack {
                        Text("Warn below")
                        Spacer()
                        Text("RM").foregroundStyle(.secondary)
                        TextField("Off", text: $lowBalanceText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(maxWidth: 110)
                    }
                } header: {
                    Text("Low balance")
                } footer: {
                    Text("Unallocated turns orange on the Savings screen when it drops below this amount. Leave empty to turn the warning off.")
                }

                Section {
                    HStack {
                        Text("Spend up to")
                        Spacer()
                        Text("RM").foregroundStyle(.secondary)
                        TextField("Off", text: $budgetText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(maxWidth: 110)
                    }
                } header: {
                    Text("Monthly budget")
                } footer: {
                    Text("Each month in the Monthly Summary shows how much of this you have spent. Leave empty for no budget.")
                }

                Section {
                    Toggle("Monthly top-up reminder", isOn: reminderBinding)
                    if reminderEnabled {
                        Picker("Day of the month", selection: $reminderDay) {
                            ForEach(Array(TopUpReminderSchedule.days), id: \.self) { day in
                                Text("\(day)").tag(day)
                            }
                        }
                        .onChange(of: reminderDay) { _, day in
                            Task { await TopUpReminder.schedule(day: day) }
                        }
                    }
                } header: {
                    Text("Reminders")
                } footer: {
                    Text(reminderDenied
                         ? "Notifications are off for Tabung. Allow them in the iOS Settings app, then try again."
                         : "A notification at 9:00 on that day each month to remind you to top up your pots.")
                }

                Section("Data") {
                    NavigationLink {
                        ArchivedPotsView()
                    } label: {
                        Label("Deleted pots", systemImage: "archivebox")
                    }

                    NavigationLink {
                        DataCheckView()
                    } label: {
                        Label("Check my data", systemImage: "checkmark.shield")
                    }

                    if let csvURL, !transactions.isEmpty {
                        ShareLink(item: csvURL) {
                            Label("Export transactions (CSV)", systemImage: "square.and.arrow.up")
                        }
                    } else {
                        Label("Export transactions (CSV)", systemImage: "square.and.arrow.up")
                            .foregroundStyle(.secondary)
                    }

                    BackupControls()

                    Button("Reset to demo data", role: .destructive) {
                        showingResetConfirmation = true
                    }
                }

                Section("About") {
                    LabeledContent("Version", value: "1.0")
                    Text("Tabung splits one bank balance into separate savings pots — so your Car and House savings stay separate, even inside a single account.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Settings")
            .task { refreshExport() }
            .onChange(of: transactions.count) { _, _ in refreshExport() }
            .confirmationDialog(
                "Reset all data?",
                isPresented: $showingResetConfirmation,
                titleVisibility: .visible
            ) {
                Button("Reset to demo data", role: .destructive) { reset() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This permanently deletes every account, pot and transaction.")
            }
        }
    }

    /// Turning the lock on or off asks for Face ID / the passcode first,
    /// so nobody can switch it off without unlocking.
    private var lockBinding: Binding<Bool> {
        Binding(
            get: { lockEnabled },
            set: { newValue in
                Task { @MainActor in
                    let reason = newValue ? "Turn on the app lock." : "Turn off the app lock."
                    if await AppLock.authenticate(reason: reason) {
                        lockEnabled = newValue
                    }
                }
            }
        )
    }

    private var reminderBinding: Binding<Bool> {
        Binding(
            get: { reminderEnabled },
            set: { newValue in
                if newValue {
                    Task { @MainActor in
                        let granted = await TopUpReminder.enable(day: reminderDay)
                        reminderEnabled = granted
                        reminderDenied = !granted
                    }
                } else {
                    TopUpReminder.disable()
                    reminderEnabled = false
                    reminderDenied = false
                }
            }
        )
    }

    private func refreshExport() {
        csvURL = try? TransactionCSV.writeFile(for: transactions)
    }

    private func reset() {
        try? SeedData.reset(context)
    }
}
