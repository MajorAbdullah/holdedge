import AppKit
import HoldEdgeCore

/// Reads where each finger is on the trackpad.
///
/// macOS only offers this to an app about its own windows, so it comes from MultitouchSupport, a
/// private framework. That is why it is opened by name and every step may fail: a future macOS
/// can change or remove it, and the app should then say so rather than crash.
@MainActor
final class TouchReader {
    var onFrame: ((TouchFrame) -> Void)?

    private struct Pad {
        var device: UnsafeMutableRawPointer
        var size: PadSize
    }

    private let framework = MultitouchFramework.load()
    /// Every list of devices handed out so far. The framework crashes if a device is freed while
    /// one of its callbacks is on the way, so they are kept.
    private var lists: [CFArray] = []
    private var pads: [UInt: Pad] = [:]
    private var isRunning = false
    /// The trackpad whose touches are being followed, when there is more than one.
    private var activePad: UInt?

    /// The reader that receives the framework's callbacks, which cannot carry any context.
    private static weak var current: TouchReader?

    init() {
        findPads()
        // A trackpad can come and go while the Mac sleeps.
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.findPads() }
        }
    }

    /// Whether there is a trackpad this app can read.
    var isAvailable: Bool { !pads.isEmpty }

    /// Starts reading. Touches are read only between `start` and `stop`.
    func start() {
        guard !isRunning, let framework else { return }
        if pads.isEmpty { findPads() }
        Self.current = self
        isRunning = true
        activePad = nil
        for pad in pads.values { _ = framework.start(pad.device, 0) }
    }

    func stop() {
        guard isRunning, let framework else { return }
        isRunning = false
        for pad in pads.values { _ = framework.stop(pad.device) }
    }

    private func findPads() {
        guard let framework, let list = framework.createList()?.takeRetainedValue() else { return }
        let wasRunning = isRunning
        stop()
        // The new list can hold the same devices, which would then report every touch twice.
        for pad in pads.values { framework.unregister(pad.device, Self.callback) }
        lists.append(list)
        pads = [:]
        for index in 0..<CFArrayGetCount(list) {
            guard let value = CFArrayGetValueAtIndex(list, index) else { continue }
            let device = UnsafeMutableRawPointer(mutating: value)
            var width: Int32 = 0
            var height: Int32 = 0
            _ = framework.surfaceSize(device, &width, &height)
            // A Magic Mouse is a touch surface too, but it is taller than it is wide.
            guard width > height, height > 0 else { continue }
            pads[UInt(bitPattern: device)] = Pad(
                device: device, size: PadSize(width: Double(width) / 100, height: Double(height) / 100))
            framework.register(device, Self.callback)
        }
        if wasRunning { start() }
    }

    private func receive(_ touches: [RawTouch], from device: UInt, at time: TimeInterval) {
        guard isRunning, let pad = pads[device] else { return }
        if activePad == nil, !touches.isEmpty { activePad = device }
        guard activePad == device else { return }
        if touches.isEmpty { activePad = nil }
        onFrame?(TouchFrame(
            time: time,
            touches: touches.map { touch in
                // The framework measures from the bottom left, as a fraction of the surface.
                Touch(id: touch.id, position: PadPoint(
                    x: touch.x * pad.size.width, y: (1 - touch.y) * pad.size.height))
            },
            pad: pad.size))
    }

    /// Called by the framework on a thread of its own, about a hundred times a second while a
    /// finger is down.
    private static let callback: MultitouchFramework.Callback = { device, data, count, _, _ in
        guard let device else { return 0 }
        let touches = RawTouch.read(data, count: Int(count))
        let id = UInt(bitPattern: device)
        let time = ProcessInfo.processInfo.systemUptime
        DispatchQueue.main.async {
            MainActor.assumeIsolated { TouchReader.current?.receive(touches, from: id, at: time) }
        }
        return 0
    }
}

/// The parts of the framework's touch record that the app uses.
struct RawTouch: Equatable, Sendable {
    var id: Int
    var x: Double
    var y: Double

    /// The size of one record, and where its fields are. There is no header for this framework;
    /// the layout is the one other open source trackpad tools have used since OS X 10.5.
    enum Layout {
        static let stride = 96
        static let id = 16
        static let state = 20
        static let x = 32
        static let y = 36
    }

    /// Reads the fingers that are pressing, leaving out those only hovering or lifting off.
    static func read(_ data: UnsafeRawPointer?, count: Int) -> [RawTouch] {
        guard let data, count > 0 else { return [] }
        return (0..<count).compactMap { index in
            let record = data + index * Layout.stride
            let state = record.loadUnaligned(fromByteOffset: Layout.state, as: Int32.self)
            // 3 is a finger landing and 4 is a finger down.
            guard state == 3 || state == 4 else { return nil }
            let x = Double(record.loadUnaligned(fromByteOffset: Layout.x, as: Float.self))
            let y = Double(record.loadUnaligned(fromByteOffset: Layout.y, as: Float.self))
            // Anything else means the layout has changed and none of this can be trusted.
            guard (-0.1...1.1).contains(x), (-0.1...1.1).contains(y) else { return nil }
            return RawTouch(
                id: Int(record.loadUnaligned(fromByteOffset: Layout.id, as: Int32.self)),
                x: min(max(x, 0), 1), y: min(max(y, 0), 1))
        }
    }
}

/// The functions used from MultitouchSupport.
@MainActor
private struct MultitouchFramework {
    typealias CreateList = @convention(c) () -> Unmanaged<CFArray>?
    typealias SurfaceSize = @convention(c) (
        UnsafeMutableRawPointer, UnsafeMutablePointer<Int32>, UnsafeMutablePointer<Int32>) -> Int32
    typealias Callback = @convention(c) (
        UnsafeMutableRawPointer?, UnsafeRawPointer?, Int32, Double, Int32) -> Int32
    typealias Register = @convention(c) (UnsafeMutableRawPointer, Callback) -> Void
    typealias Start = @convention(c) (UnsafeMutableRawPointer, Int32) -> Int32
    typealias Stop = @convention(c) (UnsafeMutableRawPointer) -> Int32

    var createList: CreateList
    var surfaceSize: SurfaceSize
    var register: Register
    var unregister: Register
    var start: Start
    var stop: Stop

    static func load() -> MultitouchFramework? {
        let path = "/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport"
        guard let handle = dlopen(path, RTLD_NOW),
              let createList = dlsym(handle, "MTDeviceCreateList"),
              let surfaceSize = dlsym(handle, "MTDeviceGetSensorSurfaceDimensions"),
              let register = dlsym(handle, "MTRegisterContactFrameCallback"),
              let unregister = dlsym(handle, "MTUnregisterContactFrameCallback"),
              let start = dlsym(handle, "MTDeviceStart"),
              let stop = dlsym(handle, "MTDeviceStop")
        else { return nil }
        return MultitouchFramework(
            createList: unsafeBitCast(createList, to: CreateList.self),
            surfaceSize: unsafeBitCast(surfaceSize, to: SurfaceSize.self),
            register: unsafeBitCast(register, to: Register.self),
            unregister: unsafeBitCast(unregister, to: Register.self),
            start: unsafeBitCast(start, to: Start.self),
            stop: unsafeBitCast(stop, to: Stop.self))
    }
}
