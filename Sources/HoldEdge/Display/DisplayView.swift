import AppKit
import HoldEdgeCore
import SwiftUI

/// One thing to show at the bottom of the screen. Dark in both appearances, like the system's own
/// volume display, so that it reads over any window.
struct DisplayView: View {
    /// Clear space around the panel, for its shadow.
    static let shadowMargin: CGFloat = 20
    static let barWidth: CGFloat = 200
    static let drawingWidth: CGFloat = 200

    static let teal = Color(red: 0.19, green: 0.82, blue: 0.78)
    static let amber = Color(red: 1.0, green: 0.73, blue: 0.22)
    static let orange = Color(red: 1.0, green: 0.56, blue: 0.16)
    static let green = Color(red: 0.36, green: 0.86, blue: 0.46)

    let content: DisplayContent
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    static func percentage(_ level: Double) -> Int {
        Int((min(max(level, 0), 1) * 100).rounded())
    }

    static func percentageText(_ level: Double) -> String {
        "\(percentage(level))%"
    }

    /// Follows the number shown, so that the crossed-out speaker never appears beside "1%".
    static func volumeSymbol(_ level: Double) -> String {
        switch percentage(level) {
        case 0: "speaker.slash.fill"
        case 1...33: "speaker.wave.1.fill"
        case 34...66: "speaker.wave.2.fill"
        default: "speaker.wave.3.fill"
        }
    }

    var body: some View {
        panel
            .environment(\.colorScheme, .dark)
            .foregroundStyle(.white)
            .fixedSize()
            .padding(Self.shadowMargin)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(accessibilityText)
    }

    @ViewBuilder
    private var panel: some View {
        switch content {
        case .level(let slider, let level):
            framed(radius: 18) { levelView(slider, level) }
        case .skip(let forward):
            pill(forward ? "Forward" : "Back") {
                symbol(forward ? "forward.fill" : "backward.fill", colour: Self.green)
            }
        case .buttons(let buttons, let highlighted):
            framed(radius: 20) { buttonRow(buttons, highlighted: highlighted) }
        case .action(let action):
            pill(action.title) { icon(for: action, size: 24) }
        case .drawing(let stroke, let pad):
            framed(radius: 18) { drawing(stroke, on: pad) }
        case .message(let text, let name):
            pill(text) { symbol(name, colour: .white) }
        }
    }

    private func framed(
        radius: CGFloat, style: RoundedCornerStyle = .continuous,
        @ViewBuilder _ inner: () -> some View) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: style)
        return inner()
            .background {
                shape.fill(Color(white: 0.11).opacity(0.9))
                    .shadow(color: .black.opacity(0.35), radius: 10, y: 4)
            }
            .overlay { shape.strokeBorder(.white.opacity(0.16), lineWidth: 1) }
    }

    private func pill(_ title: String, @ViewBuilder picture: () -> some View) -> some View {
        let image = picture()
        return framed(radius: 24, style: .circular) {
            HStack(spacing: 10) {
                image
                Text(title)
                    .font(.system(size: 15, weight: .medium))
                    .lineLimit(1)
                    .frame(maxWidth: 360)
            }
            .padding(.horizontal, 20)
            .frame(height: 48)
        }
    }

    private func symbol(_ name: String, colour: Color) -> some View {
        Image(systemName: name)
            .font(.system(size: 18, weight: .semibold))
            .foregroundStyle(colour)
            .frame(width: 26, height: 26)
    }

    /// The app's own icon where there is one, which is recognised faster than any symbol.
    @ViewBuilder
    private func icon(for action: PadAction, size: CGFloat) -> some View {
        if case .open(let path) = action, FileManager.default.fileExists(atPath: path) {
            Image(nsImage: NSWorkspace.shared.icon(forFile: path))
                .resizable()
                .frame(width: size + 4, height: size + 4)
                .frame(width: size, height: size)
        } else {
            Image(systemName: action.symbol)
                .font(.system(size: size * 0.75, weight: .medium))
                .frame(width: size, height: size)
        }
    }

    private func levelView(_ slider: SliderKind, _ level: Double) -> some View {
        let isVolume = slider == .volume
        let colour = isVolume ? Self.teal : Self.amber
        let filled = Self.barWidth * min(max(level, 0), 1)
        return HStack(spacing: 12) {
            symbol(isVolume ? Self.volumeSymbol(level) : slider.symbol, colour: colour)
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(0.18))
                // Clipped by the track, so that a very low level is not drawn as a stray dot.
                Rectangle().fill(colour)
                    .frame(width: filled)
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.08), value: filled)
            }
            .frame(width: Self.barWidth, height: 8)
            .clipShape(Capsule())
            Text(Self.percentageText(level))
                .font(.system(size: 14, weight: .semibold).monospacedDigit())
                .frame(width: 42, alignment: .trailing)
        }
        .padding(.horizontal, 18)
        .frame(height: 52)
    }

    private func buttonRow(_ buttons: [PadButton], highlighted: Int?) -> some View {
        HStack(spacing: 6) {
            ForEach(Array(buttons.enumerated()), id: \.element.id) { index, button in
                let isOn = index == highlighted
                VStack(spacing: 6) {
                    icon(for: button.action, size: 28)
                    Text(button.action.title)
                        .font(.system(size: 11, weight: isOn ? .semibold : .medium))
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .padding(.horizontal, 4)
                        .frame(width: 96)
                }
                .foregroundStyle(isOn ? Color.black.opacity(0.88) : .white)
                .frame(width: 96, height: 66)
                .background(
                    isOn ? Self.orange : .white.opacity(0.09),
                    in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
        }
        .padding(8)
    }

    private func drawing(_ stroke: [PadPoint], on pad: PadSize) -> some View {
        let scale = Self.drawingWidth / max(pad.width, 1)
        let height = (pad.height * scale).rounded()
        return Canvas { context, _ in
            guard let first = stroke.first else { return }
            let point = { (p: PadPoint) in CGPoint(x: p.x * scale, y: p.y * scale) }
            var path = Path()
            path.move(to: point(first))
            // A lone point is still a dot, because of the round caps.
            path.addLine(to: point(first))
            for next in stroke.dropFirst() { path.addLine(to: point(next)) }
            context.stroke(
                path, with: .color(.white),
                style: StrokeStyle(lineWidth: 3.5, lineCap: .round, lineJoin: .round))
        }
        .frame(width: Self.drawingWidth, height: height)
        .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(.white.opacity(0.3), lineWidth: 1)
        }
        .padding(10)
    }

    private var accessibilityText: String {
        switch content {
        case .level(let slider, let level): "\(slider.title), \(Self.percentage(level)) percent"
        case .skip(let forward): forward ? "Forward" : "Back"
        case .buttons(let buttons, let highlighted):
            if let highlighted, buttons.indices.contains(highlighted) {
                "\(buttons[highlighted].action.title), button \(highlighted + 1) of \(buttons.count)"
            } else {
                "Buttons: " + buttons.map(\.action.title).joined(separator: ", ")
            }
        case .action(let action): action.title
        case .drawing: "Drawing a shape"
        case .message(let text, _): text
        }
    }
}
