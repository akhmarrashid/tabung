import SwiftUI

struct RootTabView: View {
    var body: some View {
        TabView {
            SavingsHomeView()
                .tabItem { Label("Savings", systemImage: "tray.full.fill") }
            TransactionsView()
                .tabItem { Label("Transactions", systemImage: "list.bullet.rectangle.portrait.fill") }
            AccountsView()
                .tabItem { Label("Accounts", systemImage: "creditcard.fill") }
            SettingsView()
                .tabItem { Label("Settings", systemImage: "gearshape.fill") }
        }
    }
}
