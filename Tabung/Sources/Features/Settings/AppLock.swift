import LocalAuthentication
import SwiftUI
import UIKit

/// Optional lock that asks for Face ID / Touch ID (or the device passcode)
/// when Tabung opens or comes back from the background. Off by default;
/// turned on in Settings.
enum AppLock {
    /// `UserDefaults` / `@AppStorage` key for the Settings toggle.
    static let enabledKey = "appLockEnabled"

    /// Whether this device can lock the app at all: biometrics or at least
    /// a passcode is set up.
    static var isAvailable: Bool {
        LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: nil)
    }

    /// "Face ID", "Touch ID", "Optic ID" or "Passcode", for the toggle label.
    static var methodName: String {
        let context = LAContext()
        _ = context.canEvaluatePolicy(.deviceOwnerAuthentication, error: nil)
        switch context.biometryType {
        case .faceID: return "Face ID"
        case .touchID: return "Touch ID"
        case .opticID: return "Optic ID"
        default: return "Passcode"
        }
    }

    /// Asks for biometrics, falling back to the device passcode.
    /// `false` if the person cancels or it fails.
    static func authenticate(reason: String) async -> Bool {
        do {
            return try await LAContext().evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)
        } catch {
            return false
        }
    }
}

/// Covers the app while it's locked, or hides it in the app switcher.
struct LockScreen: View {
    /// `nil` for the app-switcher cover, which has no button.
    let unlock: (() -> Void)?

    var body: some View {
        ZStack {
            Color(.systemBackground)
                .ignoresSafeArea()
            VStack(spacing: 16) {
                Image(systemName: "lock.fill")
                    .font(.system(size: 44, weight: .semibold))
                    .foregroundStyle(.secondary)
                if let unlock {
                    Text("Tabung is locked")
                        .font(.title3.weight(.semibold))
                    Button("Unlock", action: unlock)
                        .buttonStyle(.borderedProminent)
                }
            }
        }
    }
}

/// Shows the lock screen in a window of its own, above every other window,
/// so it also covers sheets, alerts and the share sheet. An overlay on the
/// root view would sit underneath anything presented from it.
@MainActor
final class LockWindow {
    private var window: UIWindow?

    /// Nothing to set up until the lock is first shown, so this can be
    /// created anywhere, e.g. as a view's `@State` default.
    nonisolated init() {}

    /// Shows `screen`, or swaps it in if the window is already up.
    func show(_ screen: LockScreen) {
        if let controller = window?.rootViewController as? UIHostingController<LockScreen> {
            controller.rootView = screen
            return
        }
        guard let scene = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .first
        else { return }

        let window = UIWindow(windowScene: scene)
        window.windowLevel = UIWindow.Level(rawValue: UIWindow.Level.alert.rawValue + 1)
        window.rootViewController = UIHostingController(rootView: screen)
        // Visible but not key: touches still land on it (it's on top), and
        // the app's own window keeps keyboard focus for when it's unlocked.
        window.isHidden = false
        self.window = window
    }

    func hide() {
        window?.isHidden = true
        window = nil
    }
}
