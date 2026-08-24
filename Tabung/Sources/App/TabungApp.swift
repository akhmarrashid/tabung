import SwiftUI
import SwiftData

@main
struct TabungApp: App {
    let container: ModelContainer

    init() {
        do {
            container = try ModelContainer(
                for: Account.self, Pot.self, Transaction.self, Allocation.self
            )
            let context = container.mainContext
            let count = try context.fetchCount(FetchDescriptor<Account>())
            if count == 0 {
                SeedData.insert(into: context)
                try context.save()
            }
        } catch {
            fatalError("Tabung could not start: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            RootTabView()
        }
        .modelContainer(container)
    }
}
