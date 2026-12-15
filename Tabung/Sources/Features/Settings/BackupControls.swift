import SwiftUI
import SwiftData
import UniformTypeIdentifiers

/// Settings → Data rows for a full backup: share every account as a JSON
/// file, or replace everything with a file made earlier.
struct BackupControls: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Account.createdAt) private var accounts: [Account]

    /// The backup file, rebuilt when Settings appears, never on every redraw.
    @State private var backupURL: URL?
    @State private var showingImporter = false
    /// A backup that was read and checked, waiting for the owner to confirm.
    @State private var pending: BackupFile?
    @State private var outcome: Outcome?

    private struct Outcome {
        let title: String
        let message: String
    }

    var body: some View {
        Group {
            if let backupURL, !accounts.isEmpty {
                ShareLink(item: backupURL) {
                    Label("Back up all data (JSON)", systemImage: "externaldrive")
                }
            } else {
                Label("Back up all data (JSON)", systemImage: "externaldrive")
                    .foregroundStyle(.secondary)
            }

            Button {
                showingImporter = true
            } label: {
                Label("Restore from backup…", systemImage: "arrow.counterclockwise")
            }
            .task { refreshBackup() }
            .onChange(of: accounts.count) { _, _ in refreshBackup() }
            .fileImporter(isPresented: $showingImporter, allowedContentTypes: [.json]) { result in
                handleImport(result)
            }
            .confirmationDialog(
                "Replace everything?",
                isPresented: pendingBinding,
                titleVisibility: .visible,
                presenting: pending
            ) { file in
                Button("Replace with backup", role: .destructive) { restore(file) }
                Button("Cancel", role: .cancel) {}
            } message: { file in
                Text("This deletes everything in Tabung now and puts back \(summary(of: file)). It can't be undone.")
            }
            .alert(outcome?.title ?? "", isPresented: outcomeBinding) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(outcome?.message ?? "")
            }
        }
    }

    private var pendingBinding: Binding<Bool> {
        Binding(
            get: { pending != nil },
            set: { if !$0 { pending = nil } }
        )
    }

    private var outcomeBinding: Binding<Bool> {
        Binding(
            get: { outcome != nil },
            set: { if !$0 { outcome = nil } }
        )
    }

    private func summary(of file: BackupFile) -> String {
        let accountCount = file.accounts.count
        let potCount = file.potCount
        let transactionCount = file.transactionCount
        let day = file.exportedAt.formatted(date: .abbreviated, time: .omitted)
        return "the backup from \(day): \(accountCount) \(accountCount == 1 ? "account" : "accounts"), "
            + "\(potCount) \(potCount == 1 ? "pot" : "pots") and "
            + "\(transactionCount) \(transactionCount == 1 ? "transaction" : "transactions")"
    }

    private func refreshBackup() {
        backupURL = try? Backup.writeFile(for: accounts)
    }

    private func handleImport(_ result: Result<URL, Error>) {
        switch result {
        case let .failure(error):
            outcome = Outcome(title: "Couldn't open the file", message: error.localizedDescription)
        case let .success(url):
            let scoped = url.startAccessingSecurityScopedResource()
            defer {
                if scoped { url.stopAccessingSecurityScopedResource() }
            }
            do {
                let data = try Data(contentsOf: url)
                pending = try Backup.read(data)
            } catch {
                outcome = Outcome(title: "Couldn't read the backup", message: error.localizedDescription)
            }
        }
    }

    private func restore(_ file: BackupFile) {
        do {
            try Backup.restore(file, into: context)
            refreshBackup()
            outcome = Outcome(title: "Backup restored", message: "Tabung now has \(summary(of: file)).")
        } catch {
            outcome = Outcome(
                title: "Couldn't restore",
                message: "\(error.localizedDescription) Your backup file is untouched, so you can try again."
            )
        }
    }
}
