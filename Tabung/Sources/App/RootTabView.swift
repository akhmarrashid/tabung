import SwiftUI
import UIKit

@MainActor
struct RootTabView: View {
    @AppStorage(AppLock.enabledKey) private var lockEnabled = false
    @Environment(\.scenePhase) private var scenePhase

    /// Starts locked when the app lock is on and the device can still unlock it.
    @State private var isLocked = UserDefaults.standard.bool(forKey: AppLock.enabledKey) && AppLock.isAvailable
    /// Hides balances in the app switcher while the app is inactive.
    @State private var isObscured = false
    /// Ask for Face ID by itself only on launch and when coming back from
    /// the background, so cancelling doesn't bring the prompt straight back.
    @State private var shouldPrompt = true
    @State private var isAuthenticating = false
    @State private var lockWindow = LockWindow()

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
        // The lock window covers sheets too; this overlay is a fallback in
        // case no window scene is available yet at launch.
        .overlay {
            if isLocked {
                LockScreen(unlock: unlock)
            }
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .background:
                if lockEnabled {
                    // Close the keyboard so it can't show over the lock.
                    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                    isLocked = true
                    shouldPrompt = true
                }
            case .inactive:
                isObscured = lockEnabled
            case .active:
                isObscured = false
                promptIfNeeded()
            default:
                break
            }
        }
        .onChange(of: lockEnabled) { _, enabled in
            if !enabled {
                isLocked = false
                isObscured = false
            }
        }
        .onChange(of: isLocked, initial: true) { updateLockWindow() }
        .onChange(of: isObscured) { updateLockWindow() }
        .task {
            promptIfNeeded()
        }
    }

    private func updateLockWindow() {
        if isLocked {
            lockWindow.show(LockScreen(unlock: unlock))
        } else if isObscured {
            lockWindow.show(LockScreen(unlock: nil))
        } else {
            lockWindow.hide()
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
        // With no passcode or biometrics left on the device nothing can
        // unlock, and the lock would keep the data out of reach for good.
        // Removing the passcode already needed the passcode.
        guard AppLock.isAvailable else {
            isLocked = false
            return
        }
        guard !isAuthenticating else { return }
        isAuthenticating = true
        Task { @MainActor in
            let unlocked = await AppLock.authenticate(reason: "Unlock Tabung to see your savings.")
            isAuthenticating = false
            if unlocked { isLocked = false }
        }
    }
}
