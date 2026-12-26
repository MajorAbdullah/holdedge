import AppKit
import HoldEdgeCore
import SwiftUI

/// Holds what is on screen, so that one view can be updated rather than rebuilt on every frame.
@MainActor
final class DisplayModel: ObservableObject {
    @Published var content: DisplayContent = .message("", symbol: "questionmark")
}

private struct DisplayRootView: View {
    @ObservedObject var model: DisplayModel

    var body: some View {
        DisplayView(content: model.content)
    }
}

/// Shows the display at the bottom of the screen the pointer is on.
@MainActor
final class DisplayController: PadDisplaying {
    /// How far above the bottom of the usable screen the visible panel sits.
    private static let bottomGap: CGFloat = 28
    private static let fadeDuration: TimeInterval = 0.15

    let panel = DisplayPanel()
    private let model = DisplayModel()
    private let host: NSHostingView<AnyView>
    /// What the panel was last measured for. Nil until something has been shown.
    private var sizeKey: DisplaySizeKey?
    private var shownContent: DisplayContent?
    private var screenArea = NSRect.zero
    private var hideTask: Task<Void, Never>?
    private var isFading = false
    /// Raised by every show and hide, so that a fade that has been overtaken does nothing.
    private var generation = 0

    init() {
        host = NSHostingView(rootView: AnyView(DisplayRootView(model: model)))
        // The controller sizes the window itself.
        host.sizingOptions = [.intrinsicContentSize]
        panel.contentView = host
    }

    func show(_ content: DisplayContent, for seconds: TimeInterval?) {
        hideTask?.cancel()
        hideTask = nil
        generation += 1

        let wasHidden = !panel.isVisible
        if wasHidden { screenArea = Self.pointerScreenArea() }
        if content != shownContent {
            shownContent = content
            model.content = content
            let key = DisplaySizeKey(content)
            if key != sizeKey {
                sizeKey = key
                resize()
            } else if wasHidden {
                place(panel.frame.size)
            }
        } else if wasHidden {
            place(panel.frame.size)
        }

        if wasHidden || isFading {
            isFading = false
            setAlpha(1, over: 0)
            panel.orderFrontRegardless()
        }

        if let seconds {
            hideTask = Task { [weak self] in
                try? await Task.sleep(for: .seconds(seconds))
                guard !Task.isCancelled else { return }
                self?.hide()
            }
        }
    }

    func hide() {
        hideTask?.cancel()
        hideTask = nil
        guard panel.isVisible, !isFading else { return }
        generation += 1
        if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            panel.orderOut(nil)
            return
        }
        isFading = true
        let fade = generation
        setAlpha(0, over: Self.fadeDuration) { [weak self] in
            guard let self, self.generation == fade else { return }
            self.isFading = false
            self.panel.orderOut(nil)
        }
    }

    /// A change of no duration also stops a fade that is still running.
    private func setAlpha(
        _ alpha: CGFloat, over duration: TimeInterval, then: (@MainActor @Sendable () -> Void)? = nil
    ) {
        NSAnimationContext.runAnimationGroup { context in
            context.duration = duration
            panel.animator().alphaValue = alpha
        } completionHandler: {
            MainActor.assumeIsolated { then?() }
        }
    }

    private func resize() {
        host.layoutSubtreeIfNeeded()
        place(host.fittingSize)
    }

    private func place(_ size: NSSize) {
        let origin = NSPoint(
            x: (screenArea.midX - size.width / 2).rounded(),
            y: (screenArea.minY + Self.bottomGap - DisplayView.shadowMargin).rounded())
        panel.setFrame(NSRect(origin: origin, size: size), display: true)
    }

    private static func pointerScreenArea() -> NSRect {
        let pointer = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { NSMouseInRect(pointer, $0.frame, false) } ?? NSScreen.main
        return screen?.visibleFrame ?? .zero
    }
}

/// What the size of the view depends on, so that a moving finger does not cause a new measurement
/// on every frame.
private enum DisplaySizeKey: Equatable {
    case level
    case buttons([PadButton])
    case drawing(PadSize)
    case other(DisplayContent)

    init(_ content: DisplayContent) {
        switch content {
        case .level: self = .level
        case .buttons(let buttons, _): self = .buttons(buttons)
        case .drawing(_, let pad): self = .drawing(pad)
        case .skip, .action, .message: self = .other(content)
        }
    }
}
