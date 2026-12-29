import AppKit
import HoldEdgeCore
import Testing

@testable import HoldEdge

@Suite(.serialized)
@MainActor
struct DisplayControllerTests {
    private func wait(_ seconds: Double) async throws {
        try await Task.sleep(for: .seconds(seconds))
    }

    @Test func percentageText() {
        #expect(DisplayView.percentageText(0) == "0%")
        #expect(DisplayView.percentageText(0.624) == "62%")
        #expect(DisplayView.percentageText(1) == "100%")
        #expect(DisplayView.percentageText(-0.2) == "0%")
        #expect(DisplayView.percentageText(1.4) == "100%")
    }

    @Test func volumeSymbol() {
        #expect(DisplayView.volumeSymbol(0) == "speaker.slash.fill")
        #expect(DisplayView.volumeSymbol(0.02) == "speaker.wave.1.fill")
        #expect(DisplayView.volumeSymbol(0.5) == "speaker.wave.2.fill")
        #expect(DisplayView.volumeSymbol(0.9) == "speaker.wave.3.fill")
    }

    @Test func panelNeverTakesKeyboardOrMouse() {
        let panel = DisplayPanel()
        #expect(!panel.canBecomeKey)
        #expect(!panel.canBecomeMain)
        #expect(panel.ignoresMouseEvents)
        #expect(!panel.hidesOnDeactivate)
    }

    /// Full-screen apps have a Space of their own. A stationary window that has been hidden can come
    /// back on the desktop's Space only, which left the display missing from full-screen apps.
    @Test func panelCanReturnToFullScreenSpaces() {
        let behavior = DisplayPanel().collectionBehavior
        #expect(behavior.contains(.canJoinAllSpaces))
        #expect(behavior.contains(.fullScreenAuxiliary))
        #expect(!behavior.contains(.stationary))
    }

    @Test func showsAndHidesOnTime() async throws {
        let display = DisplayController()
        display.show(.skip(forward: true), for: 0.05)
        #expect(display.panel.isVisible)
        try await wait(0.4)
        #expect(!display.panel.isVisible)
    }

    @Test func nilStaysUntilHidden() async throws {
        let display = DisplayController()
        display.show(.level(.volume, 0.5), for: nil)
        try await wait(0.2)
        #expect(display.panel.isVisible)
        display.hide()
        try await wait(0.35)
        #expect(!display.panel.isVisible)
    }

    @Test func newerShowCancelsOlderHideAndFade() async throws {
        let display = DisplayController()
        display.show(.skip(forward: true), for: 0.05)
        display.show(.skip(forward: false), for: nil)
        try await wait(0.3)
        #expect(display.panel.isVisible)
        display.hide()
        display.show(.skip(forward: false), for: nil)
        try await wait(0.35)
        #expect(display.panel.isVisible)
        #expect(display.panel.alphaValue == 1)
        display.panel.orderOut(nil)
    }

    @Test func resizesOnlyWhenTheSizeChanges() {
        let display = DisplayController()
        defer { display.panel.orderOut(nil) }
        display.show(.level(.volume, 0.5), for: nil)
        let level = display.panel.frame
        #expect(level.width > DisplayView.barWidth)

        display.panel.setFrameOrigin(NSPoint(x: level.minX + 5, y: level.minY))
        let moved = display.panel.frame
        display.show(.level(.volume, 0.5), for: nil)
        display.show(.level(.volume, 1), for: nil)
        #expect(display.panel.frame == moved)

        display.show(.buttons(PadSettings.defaults.buttons, highlighted: nil), for: nil)
        #expect(display.panel.frame.width > level.width)
        #expect(display.panel.frame.height > level.height)
        display.show(.level(.volume, 0.5), for: nil)
        #expect(display.panel.frame.size == level.size)
    }
}
