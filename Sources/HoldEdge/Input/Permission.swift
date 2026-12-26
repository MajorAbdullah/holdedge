import AppKit
import ApplicationServices

/// The one permission the app needs: Accessibility. macOS requires it to notice a key held in
/// another app, to keep the pointer still, and to press keys on the user's behalf.
@MainActor
enum Permission {
    static var isGranted: Bool { AXIsProcessTrusted() }

    /// Asks macOS to show its own prompt, which also adds the app to the list in System Settings.
    static func request() {
        // The value of `kAXTrustedCheckOptionPrompt`, which Swift 6 treats as shared mutable state.
        _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
    }

    static func openSystemSettings() {
        guard let url = URL(
            string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")
        else { return }
        NSWorkspace.shared.open(url)
    }
}
