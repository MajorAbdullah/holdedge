import AppKit
import Combine

/// The menu bar item: an icon that dims when the pad cannot be used, and a short menu.
@MainActor
final class StatusItemController: NSObject, NSMenuDelegate {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let controller: PadController
    private let openSettings: () -> Void
    private let openWelcome: () -> Void
    private var observer: AnyCancellable?

    init(controller: PadController, openSettings: @escaping () -> Void, openWelcome: @escaping () -> Void) {
        self.controller = controller
        self.openSettings = openSettings
        self.openWelcome = openWelcome
        super.init()

        let image = NSImage(systemSymbolName: "rectangle.and.hand.point.up.left", accessibilityDescription: "HoldEdge")
            ?? NSImage(systemSymbolName: "hand.point.up.left", accessibilityDescription: "HoldEdge")
        image?.isTemplate = true
        item.button?.image = image

        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.delegate = self
        item.menu = menu

        // The change is announced before it is made, so look on the next turn of the run loop.
        observer = controller.objectWillChange
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.updateIcon() }
        updateIcon()
    }

    private func updateIcon() {
        item.button?.appearsDisabled = controller.status != .ready
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        updateIcon()
        menu.removeAllItems()

        let status = switch controller.status {
        case .ready: "Hold \(controller.settings.holdKey.shortTitle) and touch the trackpad"
        case .turnedOff: "Turned off"
        case .needsPermission: "Needs Accessibility access"
        case .noTrackpad: "No trackpad found"
        }
        menu.addItem(withTitle: status, action: nil, keyEquivalent: "").isEnabled = false
        if !controller.hasPermission {
            add("Allow Access…", #selector(allowAccess), to: menu)
        }
        menu.addItem(.separator())
        add(controller.settings.isEnabled ? "Turn HoldEdge Off" : "Turn HoldEdge On", #selector(toggleEnabled), to: menu)
        add("Settings…", #selector(showSettings), key: ",", to: menu)
        menu.addItem(.separator())
        add("Quit HoldEdge", #selector(quit), key: "q", to: menu)
    }

    private func add(_ title: String, _ action: Selector, key: String = "", to menu: NSMenu) {
        menu.addItem(withTitle: title, action: action, keyEquivalent: key).target = self
    }

    @objc private func allowAccess() { openWelcome() }
    @objc private func showSettings() { openSettings() }
    @objc private func toggleEnabled() { controller.settings.isEnabled.toggle() }
    @objc private func quit() { NSApp.terminate(nil) }
}
