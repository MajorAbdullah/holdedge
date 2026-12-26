import AppKit
import HoldEdgeCore

/// Watches for the hold key going down and up, in any app.
///
/// It only listens, so it can never delay or lose what the user types. The key still works in
/// shortcuts: pressing any other key while it is down counts as letting go of the control pad.
@MainActor
final class HoldKeyMonitor {
    var key: HoldKey {
        didSet { if key != oldValue { release() } }
    }
    /// Called with true when the key goes down on its own, and with false when it is let go or
    /// turns out to be part of a shortcut.
    var onChange: ((Bool) -> Void)?

    private(set) var isHeld = false
    private var monitors: [Any] = []
    private var watchdog: Timer?

    init(key: HoldKey) {
        self.key = key
    }

    /// Starts listening. Does nothing useful until Accessibility access has been granted.
    func start() {
        guard monitors.isEmpty else { return }
        let events: NSEvent.EventTypeMask = [.flagsChanged, .keyDown]
        // The global monitor sees other apps' events and the local one sees our own windows'.
        if let global = NSEvent.addGlobalMonitorForEvents(matching: events, handler: { [weak self] event in
            self?.handle(event)
        }) {
            monitors.append(global)
        }
        if let local = NSEvent.addLocalMonitorForEvents(matching: events, handler: { [weak self] event in
            self?.handle(event)
            return event
        }) {
            monitors.append(local)
        }
    }

    func stop() {
        monitors.forEach(NSEvent.removeMonitor)
        monitors = []
        release()
    }

    /// Ends the hold early. It takes a fresh press of the key to begin again.
    func release() {
        watchdog?.invalidate()
        watchdog = nil
        guard isHeld else { return }
        isHeld = false
        onChange?(false)
    }

    private func handle(_ event: NSEvent) {
        guard !SyntheticEvent.isOurs(event) else { return }
        if event.type == .flagsChanged, event.keyCode == key.keyCode {
            let modifiers = event.modifierFlags.intersection([.command, .option, .control, .shift])
            // Down, and with no other modifier: the user is not in the middle of a shortcut.
            if event.modifierFlags.rawValue & key.deviceMask != 0, modifiers == key.modifier {
                press()
            } else {
                release()
            }
        } else {
            release()
        }
    }

    private func press() {
        guard !isHeld else { return }
        isHeld = true
        onChange?(true)
        // The key's release can go missing, for example when a password field takes over the
        // keyboard. The pointer is frozen while the key is down, so never rely on that one event.
        // The keys this app presses carry no modifiers and could make the key look up for a
        // moment, so it has to look up twice in a row, by both of the counts macOS keeps.
        var missing = 0
        let timer = Timer(timeInterval: 0.2, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                let isDown = [CGEventSourceStateID.hidSystemState, .combinedSessionState].contains {
                    CGEventSource.flagsState($0).contains(self.key.eventFlag)
                }
                missing = isDown ? 0 : missing + 1
                if missing >= 2 { self.release() }
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        watchdog = timer
    }
}

private extension HoldKey {
    var keyCode: UInt16 {
        switch self {
        case .rightCommand: 54
        case .rightOption: 61
        case .rightShift: 60
        case .leftControl: 59
        }
    }

    /// The bit that tells this key apart from its twin on the other side of the keyboard. These
    /// are the `NX_DEVICE…KEYMASK` values from IOKit's `IOLLEvent.h`.
    var deviceMask: UInt {
        switch self {
        case .rightCommand: 0x10
        case .rightOption: 0x40
        case .rightShift: 0x04
        case .leftControl: 0x01
        }
    }

    var modifier: NSEvent.ModifierFlags {
        switch self {
        case .rightCommand: .command
        case .rightOption: .option
        case .rightShift: .shift
        case .leftControl: .control
        }
    }

    var eventFlag: CGEventFlags {
        switch self {
        case .rightCommand: .maskCommand
        case .rightOption: .maskAlternate
        case .rightShift: .maskShift
        case .leftControl: .maskControl
        }
    }
}
