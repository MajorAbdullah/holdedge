import AppKit

/// Marks the key presses this app makes itself, so that it does not mistake them for the user's.
enum SyntheticEvent {
    private static let tag: Int64 = 0x4544_4745  // "EDGE"

    static func mark(_ event: CGEvent) {
        event.setIntegerValueField(.eventSourceUserData, value: tag)
    }

    static func isOurs(_ event: NSEvent) -> Bool {
        event.cgEvent?.getIntegerValueField(.eventSourceUserData) == tag
    }
}
