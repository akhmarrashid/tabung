import SwiftUI
import SwiftData

/// Deleted pots, with a way to bring each one back.
struct ArchivedPotsView: View {
    @Environment(\.modelContext) private var context
    @Query(filter: #Predicate<Pot> { $0.isArchived }, sort: \Pot.createdAt)
    private var pots: [Pot]
    @State private var errorMessage: String?

    var body: some View {
        Group {
            if pots.isEmpty {
                ContentUnavailableView(
                    "No deleted pots",
                    systemImage: "archivebox",
                    description: Text("Pots you delete will show up here so you can restore them.")
                )
            } else {
                List(pots) { pot in
                    HStack {
                        Image(systemName: pot.icon)
                            .foregroundStyle(pot.themeColor)
                        VStack(alignment: .leading) {
                            Text(pot.name)
                            if let accountName = pot.account?.name {
                                Text(accountName).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        Spacer()
                        Button("Restore") { restore(pot) }
                            .buttonStyle(.bordered)
                    }
                }
            }
        }
        .navigationTitle("Deleted pots")
        .navigationBarTitleDisplayMode(.inline)
        .alert("Couldn't restore", isPresented: errorBinding) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private var errorBinding: Binding<Bool> {
        Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })
    }

    private func restore(_ pot: Pot) {
        do {
            try PotRestoring.restore(pot, in: context)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
