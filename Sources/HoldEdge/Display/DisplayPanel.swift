import AppKit

/// The see-through window the display is drawn in. It is only ever looked at, so it takes neither
/// the keyboard nor the mouse from whatever the user is working in.
final class DisplayPanel: NSPanel {
    init() {
        super.init(
            contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        // The view draws its own shadow; the window's would be recomputed on every frame.
        hasShadow = false
        ignoresMouseEvents = true
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        animationBehavior = .none
        level = .screenSaver
        // Not .stationary: once hidden, such a window can come back on the desktop's Space only, so
        // the display would not be seen in a full-screen app.
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}
