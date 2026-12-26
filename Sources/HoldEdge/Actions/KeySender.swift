import AppKit
import HoldEdgeCore

/// A key and the modifiers that go with it, exactly as the posted event carries them.
struct KeyPress: Equatable {
    static let leftArrow: CGKeyCode = 123
    static let rightArrow: CGKeyCode = 124
    private static let arrows: ClosedRange<CGKeyCode> = 123...126

    var keyCode: CGKeyCode
    var flags: CGEventFlags

    init(keyCode: CGKeyCode, modifiers: CGEventFlags = []) {
        self.keyCode = keyCode
        // Real arrow keys carry these two as well, and some apps look for them.
        flags = Self.arrows.contains(keyCode) ? modifiers.union([.maskNumericPad, .maskSecondaryFn]) : modifiers
    }

    init(_ combo: KeyCombo) {
        var modifiers: CGEventFlags = []
        if combo.command { modifiers.insert(.maskCommand) }
        if combo.option { modifiers.insert(.maskAlternate) }
        if combo.control { modifiers.insert(.maskControl) }
        if combo.shift { modifiers.insert(.maskShift) }
        self.init(keyCode: combo.keyCode, modifiers: modifiers)
    }
}

/// The play and skip keys, which are not ordinary keys. The values are the `NX_KEYTYPE_…` ones
/// from IOKit's `ev_keymap.h`.
enum MediaKey: Int {
    case playPause = 16
    case next = 17
    case previous = 18

    /// `NX_KEYDOWN` or `NX_KEYUP`, where the event expects it.
    static func state(isDown: Bool) -> Int { (isDown ? 0xA : 0xB) << 8 }

    func data1(isDown: Bool) -> Int { rawValue << 16 | Self.state(isDown: isDown) }
}

/// Presses keys on the user's behalf.
///
/// The user is holding the hold key while this happens, so every event states its own modifiers
/// and comes from a private source, or the held key would be added to it.
@MainActor
enum KeySender {
    static func send(_ press: KeyPress) {
        let source = CGEventSource(stateID: .privateState)
        for isDown in [true, false] {
            guard let event = CGEvent(keyboardEventSource: source, virtualKey: press.keyCode, keyDown: isDown)
            else { continue }
            event.flags = press.flags
            post(event)
        }
    }

    static func send(_ key: MediaKey) {
        for isDown in [true, false] {
            let event = NSEvent.otherEvent(
                with: .systemDefined, location: .zero,
                modifierFlags: NSEvent.ModifierFlags(rawValue: UInt(MediaKey.state(isDown: isDown))),
                timestamp: 0, windowNumber: 0, context: nil,
                subtype: 8, data1: key.data1(isDown: isDown), data2: -1)
            if let event = event?.cgEvent { post(event) }
        }
    }

    private static func post(_ event: CGEvent) {
        SyntheticEvent.mark(event)
        event.post(tap: .cghidEventTap)
    }
}
