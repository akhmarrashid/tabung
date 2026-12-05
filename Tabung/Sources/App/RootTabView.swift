import SwiftUI

struct RootTabView: View {
    @AppStorage(AppLock.enabledKey) private var lockEnabled = false
    @Environment(\.scenePhase) private var scenePhase

    /// Starts locked when the app lock is on.
    @State private var isLocked = UserDefaults.standard.bool(forKey: AppLock.enabledKey)
    /// Ask for Face ID by itself only on launch and when coming back from
    /// the background, so cancelling doesn't bring the prompt straight back.
    @State private var shouldPrompt = true
    @State private var isAuthenticating = false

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
        .overlay {
            if isLocked {
                LockScreen(unlock: unlock)
            }
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .background:
                if lockEnabled {
                    isLocked = true
                    shouldPrompt = true
                }
            case .active:
                promptIfNeeded()
            default:
                break
            }
        }
        .onChange(of: lockEnabled) { _, enabled in
            if !enabled { isLocked = false }
        }
        .task {
            promptIfNeeded()
        }
    }

    /// Face ID can only be asked for while the app is active; at launch the
    /// `.active` change runs this again if `.task` was too early.
    private func promptIfNeeded() {
        guard isLocked, shouldPrompt, scenePhase == .active else { return }
        shouldPrompt = false
        unlock()
    }

    private func unlock() {
        guard !isAuthenticating else { return }
        isAuthenticating = true
        Task {
            let unlocked = await AppLock.authenticate(reason: "Unlock Tabung to see your savings.")
            isAuthenticating = false
            if unlocked { isLocked = false }
        }
    }
}
