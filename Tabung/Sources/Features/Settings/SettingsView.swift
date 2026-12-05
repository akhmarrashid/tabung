import SwiftUI
import SwiftData

struct SettingsView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Transaction.date) private var transactions: [Transaction]
    @State private var showingResetConfirmation = false
    @AppStorage(AppLock.enabledKey) private var lockEnabled = false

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

                Section("Data") {
                    NavigationLink {
                        ArchivedPotsView()
                    } label: {
                        Label("Deleted pots", systemImage: "archivebox")
                    }

                    ShareLink(item: csvURL) {
                        Label("Export transactions (CSV)", systemImage: "square.and.arrow.up")
                    }
                    .disabled(transactions.isEmpty)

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

    private var csvURL: URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("Tabung-Transactions.csv")
        try? TransactionCSV.build(from: transactions).write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    private func reset() {
        try? SeedData.reset(context)
    }
}
