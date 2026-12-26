import AppKit
import HoldEdgeCore
import SwiftUI

/// A menu of everything a button or a shape can do.
struct ActionPicker: View {
    @Binding var action: PadAction
    @ViewState private var editor: Editor?

    private enum Editor: String, Identifiable {
        case link, shortcut
        var id: String { rawValue }
    }

    var body: some View {
        Menu {
            Section("Media") { items([.playPause, .nextTrack, .previousTrack, .mute]) }
            Section("Screen") {
                items([.screenshotArea, .screenshotScreen, .showDesktop, .missionControl, .appWindows])
            }
            Section("Open") {
                Button("App or File…", action: chooseFile)
                Button("Web Link…") { editor = .link }
            }
            Section("Shortcut") {
                Button("Keyboard Shortcut…") { editor = .shortcut }
            }
            Divider()
            items([.none])
        } label: {
            HStack(spacing: 6) {
                icon
                Text(shortTitle)
            }
        }
        .fixedSize()
        .frame(width: 200, alignment: .leading)
        .accessibilityValue(action.title)
        .popover(item: $editor, arrowEdge: .bottom) { editor in
            switch editor {
            case .link:
                LinkField(initial: currentLink) {
                    action = .link($0)
                    self.editor = nil
                }
            case .shortcut:
                ShortcutRecorder(
                    record: {
                        action = .shortcut($0)
                        self.editor = nil
                    },
                    cancel: { self.editor = nil })
            }
        }
    }

    private func items(_ actions: [PadAction]) -> some View {
        ForEach(actions, id: \.self) { item in
            Button(item.title, systemImage: item.symbol) { action = item }
        }
    }

    /// Cut short so that a long file name or address can't push the menu out of its row.
    private var shortTitle: String {
        action.title.count > 22 ? "\(action.title.prefix(21))…" : action.title
    }

    /// The app's or file's own icon when opening one, and a symbol otherwise.
    @ViewBuilder private var icon: some View {
        if case .open(let path) = action, FileManager.default.fileExists(atPath: path) {
            Image(nsImage: Self.fileIcon(path))
        } else {
            Image(systemName: action.symbol)
        }
    }

    private static func fileIcon(_ path: String) -> NSImage {
        let image = NSWorkspace.shared.icon(forFile: path)
        image.size = NSSize(width: 16, height: 16)
        return image
    }

    private var currentLink: String {
        if case .link(let address) = action { address } else { "" }
    }

    private func chooseFile() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.prompt = "Choose"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        action = .open(path: url.path)
    }
}

/// Types a web address, and accepts only one that may be opened.
struct LinkField: View {
    let done: (String) -> Void
    @ViewState private var text: String

    init(initial: String = "", done: @escaping (String) -> Void) {
        self.done = done
        _text = ViewState(initialValue: initial)
    }

    /// The address to save for what was typed, or nil if it is refused.
    static func address(from text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return ActionRunner.url(forLink: trimmed) == nil ? nil : trimmed
    }

    var body: some View {
        let address = Self.address(from: text)
        VStack(alignment: .leading, spacing: 10) {
            Text("Web link")
                .font(.headline)
            TextField("example.com", text: $text)
                .textFieldStyle(.roundedBorder)
                .accessibilityLabel("Web address")
                .onSubmit { if let address { done(address) } }
            HStack {
                Text(address == nil && !text.isEmpty ? "This address can't be opened." : "")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Use Link") { if let address { done(address) } }
                    .keyboardShortcut(.defaultAction)
                    .disabled(address == nil)
            }
        }
        .padding(14)
        .frame(width: 320)
    }
}
