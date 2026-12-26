import SwiftUI

/// The welcome window's contents, following the controller as access is granted.
struct WelcomeContainer: View {
    @ObservedObject var controller: PadController
    let done: () -> Void

    var body: some View {
        WelcomeView(
            isGranted: controller.hasPermission,
            holdKey: controller.settings.holdKey.shortTitle,
            openSystemSettings: {
                Permission.request()
                Permission.openSystemSettings()
            },
            done: done)
    }
}

/// Explains the app and asks for Accessibility access, then says it is ready.
struct WelcomeView: View {
    let isGranted: Bool
    let holdKey: String
    let openSystemSettings: () -> Void
    let done: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 6) {
                Text(isGranted ? "You're set" : "Welcome to HoldEdge")
                    .font(.title.weight(.semibold))
                paragraph(isGranted
                    ? "Hold \(holdKey) and slide a finger along the right edge of the trackpad."
                    : "Hold \(holdKey) and your trackpad becomes a control pad, with sliders on the edges, buttons along the top and shapes you draw in the middle.")
            }

            TrackpadDiagram(highlightsRightEdge: isGranted)
                .frame(maxWidth: .infinity)

            if isGranted {
                HStack {
                    Spacer()
                    Button("Done", action: done)
                        .buttonStyle(.borderedProminent)
                        .keyboardShortcut(.defaultAction)
                }
                .controlSize(.large)
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    paragraph("HoldEdge needs your permission to notice the held key, keep the pointer still, and press keys for you.")
                    paragraph("Touches are read only while the key is held. They are never saved or sent anywhere.")
                }
                Divider()
                VStack(alignment: .trailing, spacing: 14) {
                    paragraph("Turn on HoldEdge under Privacy & Security. Newer versions of macOS may name the list something other than \u{201C}Accessibility\u{201D}.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Button("Open System Settings", action: openSystemSettings)
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                        .keyboardShortcut(.defaultAction)
                }
            }
        }
        .padding(28)
        .frame(width: 460)
    }

    private func paragraph(_ text: String) -> some View {
        Text(text).fixedSize(horizontal: false, vertical: true)
    }
}

/// A trackpad seen from above, with what each edge and the middle do to begin with.
private struct TrackpadDiagram: View {
    let highlightsRightEdge: Bool

    var body: some View {
        VStack(spacing: 8) {
            label("Buttons")
            HStack(spacing: 10) {
                label("Brightness").frame(width: 76, alignment: .trailing)
                pad
                label("Volume", isStrong: highlightsRightEdge).frame(width: 76, alignment: .leading)
            }
            label("Skip")
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            "Trackpad: buttons on the top edge, brightness on the left, volume on the right, skip on the bottom, drawing in the middle.")
    }

    private var pad: some View {
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        return shape
            .fill(Color.primary.opacity(0.05))
            .overlay(shape.strokeBorder(Color.primary.opacity(0.2), lineWidth: 1))
            .overlay(alignment: .top) { edge(.orange, width: 140, height: 5).padding(.top, 9) }
            .overlay(alignment: .bottom) { edge(.green, width: 140, height: 5).padding(.bottom, 9) }
            .overlay(alignment: .leading) { edge(.yellow, width: 5, height: 84).padding(.leading, 9) }
            .overlay(alignment: .trailing) { edge(.teal, width: 5, height: 84).padding(.trailing, 9) }
            .overlay { label("Draw") }
            .frame(width: 216, height: 144)
    }

    private func edge(_ color: Color, width: CGFloat, height: CGFloat) -> some View {
        Capsule()
            .fill(color)
            .frame(width: width, height: height)
            .opacity(highlightsRightEdge && color != .teal ? 0.25 : 1)
    }

    private func label(_ text: String, isStrong: Bool = false) -> some View {
        Text(text)
            .font(.callout.weight(isStrong ? .semibold : .regular))
            .foregroundStyle(isStrong ? .primary : .secondary)
    }
}
