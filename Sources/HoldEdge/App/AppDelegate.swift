import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let controller = PadController(
        store: SettingsStore(defaults: Diagnostics.current.isTrial ? nil : .standard),
        actions: ActionRunner(),
        display: DisplayController())
    private var statusItem: StatusItemController?
    private var settingsWindow: NSWindow?
    private var welcomeWindow: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        installMainMenu()
        statusItem = StatusItemController(
            controller: controller,
            openSettings: { [weak self] in self?.showSettings() },
            openWelcome: { [weak self] in self?.showWelcome() })

        // A run that only saves pictures must not listen for keys or ask for anything.
        if let directory = Diagnostics.current.uiDumpDirectory {
            Task {
                await UIDump.run(controller: controller, into: directory)
                NSApp.terminate(nil)
            }
            return
        }

        controller.start()
        if !controller.hasPermission { showWelcome() }
    }

    func applicationWillTerminate(_ notification: Notification) {
        controller.stop()
    }

    /// Opening the app again while it is running (from Finder or Spotlight) shows its settings,
    /// since there is no Dock icon or main window to bring forward.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showSettings()
        return true
    }

    @objc private func showSettings() {
        if settingsWindow == nil {
            settingsWindow = makeWindow(
                title: "HoldEdge Settings",
                content: NSHostingController(rootView: SettingsView(controller: controller)))
        }
        bringForward(settingsWindow)
    }

    private func showWelcome() {
        if welcomeWindow == nil {
            let content = WelcomeContainer(controller: controller) { [weak self] in
                self?.welcomeWindow?.performClose(nil)
            }
            welcomeWindow = makeWindow(title: "Welcome to HoldEdge", content: NSHostingController(rootView: content))
        }
        bringForward(welcomeWindow)
    }

    private func makeWindow(title: String, content: NSViewController) -> NSWindow {
        let window = NSWindow(contentViewController: content)
        window.title = title
        window.styleMask = [.titled, .closable]
        window.isReleasedWhenClosed = false
        window.layoutIfNeeded()
        window.center()
        return window
    }

    private func bringForward(_ window: NSWindow?) {
        NSApp.activate()
        window?.makeKeyAndOrderFront(nil)
    }

    /// The app has no visible menu bar, but keyboard shortcuts are still looked up in the main
    /// menu, so this is what makes ⌘Q, ⌘W, ⌘, and copy and paste in text fields work.
    private func installMainMenu() {
        let mainMenu = NSMenu()

        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "Settings…", action: #selector(showSettings), keyEquivalent: ",").target = self
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Quit HoldEdge", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")

        let fileMenu = NSMenu(title: "File")
        fileMenu.addItem(withTitle: "Close Window", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")

        let editMenu = NSMenu(title: "Edit")
        editMenu.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        editMenu.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "Z")
        editMenu.addItem(.separator())
        editMenu.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")

        for menu in [appMenu, fileMenu, editMenu] {
            let item = NSMenuItem()
            item.submenu = menu
            mainMenu.addItem(item)
        }
        NSApp.mainMenu = mainMenu
    }
}
