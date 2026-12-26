import AppKit
import SwiftUI

/// Draws its controls as the window in use would, without taking the keyboard from anyone.
private final class ActiveLookingWindow: NSWindow {
    override var isKeyWindow: Bool { true }
    override var isMainWindow: Bool { true }
}

/// Saves a picture of every view, for looking at after a visual change.
@MainActor
enum UIDump {
    static func run(controller: PadController, into directory: URL) async {
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let holdKey = controller.settings.holdKey.shortTitle
        for dark in [false, true] {
            let appearance = dark ? "dark" : "light"
            for isGranted in [false, true] {
                let view = WelcomeView(isGranted: isGranted, holdKey: holdKey, openSystemSettings: {}, done: {})
                await save(view, as: "welcome-\(isGranted ? "ready" : "access")-\(appearance)", dark: dark, in: directory)
            }
            await DisplayDump.save(dark: dark, suffix: appearance, in: directory)
            await SettingsDump.save(dark: dark, suffix: appearance, in: directory)
        }
    }

    /// Lays the view out in a window nobody can see and writes it as a PNG at 2x.
    static func save(_ view: some View, as name: String, dark: Bool = false, in directory: URL) async {
        let host = NSHostingView(rootView: view
            .background(Color(nsColor: .windowBackgroundColor))
            // Otherwise buttons are drawn greyed out, as in a window that is not in use.
            .environment(\.controlActiveState, .key))
        let window = ActiveLookingWindow(
            contentRect: NSRect(origin: NSPoint(x: -20000, y: -20000), size: host.fittingSize),
            styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        window.contentView = host
        window.orderFrontRegardless()
        defer { window.close() }

        try? await Task.sleep(for: .milliseconds(300))
        window.setContentSize(host.fittingSize)
        host.layoutSubtreeIfNeeded()

        let size = host.bounds.size
        guard let bitmap = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: Int(size.width * 2), pixelsHigh: Int(size.height * 2),
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)
        else { return }
        bitmap.size = size
        host.cacheDisplay(in: host.bounds, to: bitmap)
        do {
            guard let data = bitmap.representation(using: .png, properties: [:]) else { return }
            try data.write(to: directory.appendingPathComponent("\(name).png"))
        } catch {
            print("Could not save \(name): \(error.localizedDescription)")
        }
    }
}
