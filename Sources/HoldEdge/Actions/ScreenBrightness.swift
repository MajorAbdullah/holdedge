import CoreGraphics
import Darwin

/// The brightness of the Mac's own screen, or of the main display when there is none built in.
///
/// macOS has no public call for this, so it uses the private DisplayServices framework, loaded
/// only when first needed. If a future macOS drops it, brightness reads as not changeable.
@MainActor
enum ScreenBrightness {
    private typealias Get = @convention(c) (CGDirectDisplayID, UnsafeMutablePointer<Float>) -> Int32
    private typealias Set = @convention(c) (CGDirectDisplayID, Float) -> Int32

    private static let framework = dlopen(
        "/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_LAZY)
    private static let get: Get? = function("DisplayServicesGetBrightness")
    private static let set: Set? = function("DisplayServicesSetBrightness")

    private static func function<Function>(_ name: String) -> Function? {
        guard let framework, let symbol = dlsym(framework, name) else { return nil }
        return unsafeBitCast(symbol, to: Function.self)
    }

    /// From 0 to 1, or nil if this screen's brightness cannot be read.
    static func level() -> Double? {
        guard let get else { return nil }
        var value: Float = 0
        guard get(display(), &value) == 0, value.isFinite else { return nil }
        return Double(value)
    }

    @discardableResult
    static func setLevel(_ level: Double) -> Bool {
        guard let set else { return false }
        return set(display(), Float(level)) == 0
    }

    private static func display() -> CGDirectDisplayID {
        var displays = [CGDirectDisplayID](repeating: 0, count: 16)
        var count: UInt32 = 0
        guard CGGetOnlineDisplayList(UInt32(displays.count), &displays, &count) == .success else {
            return CGMainDisplayID()
        }
        return displays.prefix(Int(count)).first { CGDisplayIsBuiltin($0) != 0 } ?? CGMainDisplayID()
    }
}
