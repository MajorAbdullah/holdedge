import AppKit
import HoldEdgeCore
import SwiftUI

/// The switches that are about the app as a whole.
struct GeneralTab: View {
    @ObservedObject var controller: PadController
    @ViewState private var opensAtLogin = false
    @ViewState private var loginProblem: String?

    var body: some View {
        Form {
            Section {
                Toggle("HoldEdge is on", isOn: $controller.settings.isEnabled)
                Picker("Hold key", selection: $controller.settings.holdKey) {
                    ForEach(HoldKey.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                Toggle("Show levels and buttons on screen", isOn: $controller.settings.showsDisplay)
            }

            Section {
                Toggle("Open at login", isOn: Binding(get: { opensAtLogin }, set: setOpensAtLogin))
                if let loginProblem {
                    Label(loginProblem, systemImage: "exclamationmark.circle")
                        .font(.callout)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Section {
                LabeledContent {
                    Button("Open System Settings") {
                        if !controller.hasPermission { Permission.request() }
                        Permission.openSystemSettings()
                    }
                } label: {
                    Label(
                        "Accessibility access: \(controller.hasPermission ? "allowed" : "needed")",
                        systemImage: controller.hasPermission ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                }
            } footer: {
                Text("Needed to notice the held key, keep the pointer still and press keys for you.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .formStyle(.grouped)
        .toggleStyle(.switch)
        .onAppear { opensAtLogin = LoginItem.isEnabled }
        // It can be changed in System Settings while this window is open.
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            opensAtLogin = LoginItem.isEnabled
        }
    }

    private func setOpensAtLogin(_ enabled: Bool) {
        loginProblem = nil
        do {
            try LoginItem.setEnabled(enabled)
        } catch {
            loginProblem = "Couldn't change this: \(error.localizedDescription)"
        }
        opensAtLogin = LoginItem.isEnabled
        if enabled, !opensAtLogin, loginProblem == nil {
            loginProblem = "Allow HoldEdge under Login Items in System Settings to finish."
        }
    }
}
