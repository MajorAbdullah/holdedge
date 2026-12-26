import AppKit
import HoldEdgeCore
import SwiftUI

/// The names keys are shown by, and which combinations may be recorded.
enum ShortcutKeys {
    private static let named: [UInt16: String] = [
        36: "Return", 76: "Enter", 48: "Tab", 49: "Space", 51: "⌫", 117: "⌦", 53: "Esc",
        123: "←", 124: "→", 125: "↓", 126: "↑",
        115: "Home", 119: "End", 116: "Page Up", 121: "Page Down",
    ]

    private static let functionKeys: [UInt16: String] = [
        122: "F1", 120: "F2", 99: "F3", 118: "F4", 96: "F5", 97: "F6", 98: "F7", 100: "F8",
        101: "F9", 109: "F10", 103: "F11", 111: "F12", 105: "F13", 107: "F14", 113: "F15",
        106: "F16", 64: "F17", 79: "F18", 80: "F19", 90: "F20",
    ]

    static let escape: UInt16 = 53

    /// What to call a key, or nil for one that can't be shown.
    static func name(keyCode: UInt16, characters: String?) -> String? {
        if let name = named[keyCode] ?? functionKeys[keyCode] { return name }
        guard let characters, let first = characters.unicodeScalars.first,
              !CharacterSet.whitespacesAndNewlines.union(.controlCharacters).contains(first),
              // AppKit's stand-ins for keys with no character.
              !(0xF700...0xF8FF).contains(first.value)
        else { return nil }
        return characters.uppercased()
    }

    /// A shortcut needs ⌘, ⌥ or ⌃, so that ordinary typing is never one. Function keys may be bare.
    static func isAccepted(keyCode: UInt16, command: Bool, option: Bool, control: Bool) -> Bool {
        command || option || control || functionKeys[keyCode] != nil
    }
}

/// Listens for the next key press, keeping it from doing whatever it usually does.
@MainActor
private final class KeyListener: ObservableObject {
    @Published private(set) var refused = false
    private var monitor: Any?

    func start(record: @escaping (KeyCombo) -> Void, cancel: @escaping () -> Void) {
        stop()
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            let keyCode = event.keyCode
            let flags = event.modifierFlags
            let characters = event.characters(byApplyingModifiers: []) ?? event.charactersIgnoringModifiers
            MainActor.assumeIsolated {
                self?.pressed(keyCode, flags, characters, record: record, cancel: cancel)
            }
            // Swallowed, so that ⌘Q or ⌘W is recorded and not carried out.
            return nil
        }
    }

    func stop() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
    }

    private func pressed(
        _ keyCode: UInt16, _ flags: NSEvent.ModifierFlags, _ characters: String?,
        record: (KeyCombo) -> Void, cancel: () -> Void
    ) {
        let command = flags.contains(.command), option = flags.contains(.option)
        let control = flags.contains(.control), shift = flags.contains(.shift)
        if keyCode == ShortcutKeys.escape, !(command || option || control || shift) {
            stop()
            cancel()
        } else if ShortcutKeys.isAccepted(keyCode: keyCode, command: command, option: option, control: control),
                  let name = ShortcutKeys.name(keyCode: keyCode, characters: characters) {
            stop()
            record(KeyCombo(
                keyCode: keyCode, keyName: name,
                command: command, option: option, control: control, shift: shift))
        } else {
            refused = true
        }
    }
}

/// Waits for a shortcut to be pressed.
struct ShortcutRecorder: View {
    let record: (KeyCombo) -> Void
    let cancel: () -> Void
    @StateObject private var listener = KeyListener()

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Press a shortcut")
                .font(.headline)
            Text(listener.refused
                ? "Include ⌘, ⌥ or ⌃, or use a function key."
                : "For example ⌘⇧K. Press Escape to cancel.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(width: 280, alignment: .leading)
        .onAppear { listener.start(record: record, cancel: cancel) }
        .onDisappear { listener.stop() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didResignActiveNotification)) { _ in
            listener.stop()
            cancel()
        }
    }
}
