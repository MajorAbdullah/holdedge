import CoreGraphics
import Foundation

/// Keeps the pointer where it is while the trackpad is a control pad, and keeps taps that belong
/// to a gesture from also landing as clicks.
@MainActor
final class PointerLock {
    /// Asked about each click that arrives; true means the gesture has used it.
    var claimsClick: () -> Bool = { false }

    private var tap: CFMachPort?
    private var isLocked = false
    private var anchor: CGPoint = .zero
    private var holdsClick = false
    private var disableTap: DispatchWorkItem?

    /// How long after letting go of the key a tap can still turn into a click. macOS holds a tap
    /// back for a moment to see whether it is the start of a double tap.
    private static let clickDelay = 0.35

    func lock() {
        disableTap?.cancel()
        disableTap = nil
        guard !isLocked else { return }
        if tap == nil { tap = makeTap() }
        // Without the tap there is no way to stop clicks, so leave the pointer alone too.
        guard let tap else { return }
        isLocked = true
        anchor = CGEvent(source: nil)?.location ?? .zero
        CGEvent.tapEnable(tap: tap, enable: true)
        CursorConnection.allowBackgroundControl()
        CGAssociateMouseAndMouseCursorPosition(0)
    }

    func unlock() {
        guard isLocked else { return }
        isLocked = false
        CGAssociateMouseAndMouseCursorPosition(1)
        let work = DispatchWorkItem { [weak self] in
            MainActor.assumeIsolated {
                guard let self, let tap = self.tap, !self.isLocked else { return }
                CGEvent.tapEnable(tap: tap, enable: false)
                self.holdsClick = false
            }
        }
        disableTap = work
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.clickDelay, execute: work)
    }

    /// Whether to keep this event from reaching the app under the pointer.
    private func swallows(_ type: CGEventType, at location: CGPoint) -> Bool {
        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            if let tap, isLocked { CGEvent.tapEnable(tap: tap, enable: true) }
            return false
        case .mouseMoved:
            guard isLocked else { return false }
            // The pointer should not have moved at all. If this Mac moved it anyway, put it back.
            if hypot(location.x - anchor.x, location.y - anchor.y) > 0.5 {
                CGWarpMouseCursorPosition(anchor)
            }
            return true
        case .leftMouseDown:
            holdsClick = claimsClick()
            return holdsClick
        case .leftMouseDragged:
            return holdsClick
        case .leftMouseUp:
            defer { holdsClick = false }
            return holdsClick
        default:
            return false
        }
    }

    private func makeTap() -> CFMachPort? {
        let types: [CGEventType] = [.mouseMoved, .leftMouseDown, .leftMouseDragged, .leftMouseUp]
        let mask = types.reduce(CGEventMask(0)) { $0 | (1 << CGEventMask($1.rawValue)) }
        let callback: CGEventTapCallBack = { _, type, event, context in
            guard let context else { return Unmanaged.passUnretained(event) }
            let location = event.location
            // The tap's source is on the main run loop, so this is already the main thread.
            let address = UInt(bitPattern: context)
            let swallow = MainActor.assumeIsolated {
                guard let context = UnsafeRawPointer(bitPattern: address) else { return false }
                return Unmanaged<PointerLock>.fromOpaque(context).takeUnretainedValue()
                    .swallows(type, at: location)
            }
            return swallow ? nil : Unmanaged.passUnretained(event)
        }
        guard let port = CGEvent.tapCreate(
            tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
            eventsOfInterest: mask, callback: callback,
            // The controller keeps this object for as long as the app runs.
            userInfo: Unmanaged.passUnretained(self).toOpaque())
        else { return nil }
        let source = CFMachPortCreateRunLoopSource(nil, port, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: port, enable: false)
        return port
    }
}

/// macOS lets only the app in front hold the pointer still. This private setting lifts that for
/// our own connection to the window server.
@MainActor
private enum CursorConnection {
    private typealias DefaultConnection = @convention(c) () -> Int32
    private typealias SetProperty = @convention(c) (Int32, Int32, CFString, CFTypeRef) -> Int32
    private static var isDone = false

    static func allowBackgroundControl() {
        guard !isDone else { return }
        isDone = true
        let everywhere = UnsafeMutableRawPointer(bitPattern: -2)  // RTLD_DEFAULT
        guard let connection = dlsym(everywhere, "_CGSDefaultConnection"),
              let setProperty = dlsym(everywhere, "CGSSetConnectionProperty")
        else { return }
        let id = unsafeBitCast(connection, to: DefaultConnection.self)()
        _ = unsafeBitCast(setProperty, to: SetProperty.self)(
            id, id, "SetsCursorInBackground" as CFString, kCFBooleanTrue)
    }
}
