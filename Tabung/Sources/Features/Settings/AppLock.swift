import LocalAuthentication
import SwiftUI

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

/// Covers the app while it's locked.
struct LockScreen: View {
    let unlock: () -> Void

    var body: some View {
        ZStack {
            Color(.systemBackground)
                .ignoresSafeArea()
            VStack(spacing: 16) {
                Image(systemName: "lock.fill")
                    .font(.system(size: 44, weight: .semibold))
                    .foregroundStyle(.secondary)
                Text("Tabung is locked")
                    .font(.title3.weight(.semibold))
                Button("Unlock", action: unlock)
                    .buttonStyle(.borderedProminent)
            }
        }
    }
}
