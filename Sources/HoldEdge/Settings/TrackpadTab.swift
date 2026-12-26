import HoldEdgeCore
import SwiftUI

/// What the edges of the trackpad do.
struct TrackpadTab: View {
    @ObservedObject var controller: PadController

    var body: some View {
        Form {
            Section {
                TrackpadDrawing(settings: controller.settings, pad: controller.padSize)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }

            Section("Edges") {
                sliderPicker("Left edge", selection: $controller.settings.left, color: EdgeColor.left)
                sliderPicker("Right edge", selection: $controller.settings.right, color: EdgeColor.right)
                sliderPicker("Bottom edge", selection: $controller.settings.bottom, color: EdgeColor.bottom)
                LabeledContent("Edge width") {
                    HStack {
                        Slider(value: edgeWidth, in: PadSettings.edgeWidthRange) { Text("Edge width") }
                            .labelsHidden()
                            .frame(width: 200)
                            .accessibilityValue("\(Int(controller.settings.edgeWidth.rounded())) millimetres")
                        Text("\(Int(controller.settings.edgeWidth.rounded())) mm")
                            .monospacedDigit()
                            .frame(width: 44, alignment: .trailing)
                    }
                }
            }

            Section {
                ForEach(controller.settings.buttons) { button in
                    row(for: button.id)
                }
                Button("Add Button", systemImage: "plus") {
                    controller.settings.buttons.append(PadButton(action: .none))
                }
                .disabled(controller.settings.buttons.count >= PadSettings.buttonLimit)
            } header: {
                HStack(spacing: 6) {
                    EdgeDot(color: EdgeColor.top)
                    Text("Top edge buttons")
                }
            } footer: {
                Text("Buttons run from left to right, up to \(PadSettings.buttonLimit). Drag a handle or use the arrows to reorder. With no buttons, the top edge is off.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .formStyle(.grouped)
    }

    /// Whole millimetres.
    private var edgeWidth: Binding<Double> {
        Binding(
            get: { controller.settings.edgeWidth },
            set: { controller.settings.edgeWidth = $0.rounded() })
    }

    private func sliderPicker(_ title: String, selection: Binding<SliderKind>, color: Color) -> some View {
        Picker(selection: selection) {
            ForEach(SliderKind.allCases, id: \.self) { Text($0.title).tag($0) }
        } label: {
            HStack(spacing: 6) {
                EdgeDot(color: color)
                Text(title)
            }
        }
    }

    private func row(for id: UUID) -> some View {
        let index = controller.settings.buttons.firstIndex { $0.id == id } ?? 0
        let count = controller.settings.buttons.count
        let number = "button \(index + 1)"
        return HStack(spacing: 8) {
            Image(systemName: "line.3.horizontal")
                .foregroundStyle(.secondary)
                .frame(width: 20, height: 20)
                .contentShape(Rectangle())
                .draggable(id.uuidString)
                .help("Drag to reorder")
                .accessibilityHidden(true)
            ActionPicker(action: action(of: id))
                .accessibilityLabel("Action for \(number)")
            Spacer(minLength: 8)
            iconButton("chevron.up", "Move \(number) left") { move(id, to: index - 1) }
                .disabled(index == 0)
            iconButton("chevron.down", "Move \(number) right") { move(id, to: index + 1) }
                .disabled(index >= count - 1)
            iconButton("minus.circle", "Remove \(number)") {
                controller.settings.buttons.removeAll { $0.id == id }
            }
        }
        .dropDestination(for: String.self) { items, _ in
            guard let dragged = items.first.flatMap(UUID.init(uuidString:)),
                  let target = controller.settings.buttons.firstIndex(where: { $0.id == id })
            else { return false }
            move(dragged, to: target)
            return true
        }
    }

    private func iconButton(_ symbol: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).frame(width: 16, height: 16)
        }
        .buttonStyle(.borderless)
        .help(label)
        .accessibilityLabel(label)
    }

    private func move(_ id: UUID, to target: Int) {
        var buttons = controller.settings.buttons
        guard let source = buttons.firstIndex(where: { $0.id == id }), buttons.indices.contains(target) else { return }
        let button = buttons.remove(at: source)
        buttons.insert(button, at: target)
        controller.settings.buttons = buttons
    }

    private func action(of id: UUID) -> Binding<PadAction> {
        Binding(
            get: { controller.settings.buttons.first { $0.id == id }?.action ?? .none },
            set: { action in
                guard let index = controller.settings.buttons.firstIndex(where: { $0.id == id }) else { return }
                controller.settings.buttons[index].action = action
            })
    }
}

private enum EdgeColor {
    static let left = Color(red: 0.93, green: 0.66, blue: 0.05)
    static let right = Color.teal
    static let bottom = Color.green
    static let top = Color.orange
}

private struct EdgeDot: View {
    let color: Color

    var body: some View {
        Circle().fill(color).frame(width: 9, height: 9).accessibilityHidden(true)
    }
}

/// The trackpad in its true proportions, with each edge as wide as it is set.
private struct TrackpadDrawing: View {
    let settings: PadSettings
    let pad: PadSize

    private let width: CGFloat = 340

    var body: some View {
        let scale = width / pad.width
        let height = pad.height * scale
        let edge = settings.edgeWidth * scale
        // The buttons take the top corners, and the sides take the bottom ones.
        let top = settings.buttons.isEmpty ? 0 : edge
        let outline = RoundedRectangle(cornerRadius: 14, style: .continuous)

        ZStack(alignment: .topLeading) {
            Color.primary.opacity(0.04)
            // When off it stops short of the corners, which the sides then have to themselves.
            topStrip(width: settings.buttons.isEmpty ? width - 2 * edge : width, height: edge)
                .offset(x: settings.buttons.isEmpty ? edge : 0)
            sideStrip(settings.left, color: EdgeColor.left, width: edge, height: height - top)
                .offset(y: top)
            sideStrip(settings.right, color: EdgeColor.right, width: edge, height: height - top)
                .offset(x: width - edge, y: top)
            sideStrip(settings.bottom, color: EdgeColor.bottom, width: width - 2 * edge, height: edge)
                .offset(x: edge, y: height - edge)
            Text("Draw shapes here")
                .font(.callout)
                .foregroundStyle(.secondary)
                .frame(width: width, height: height)
        }
        .frame(width: width, height: height)
        .clipShape(outline)
        .overlay(outline.strokeBorder(Color.primary.opacity(0.3), lineWidth: 1))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(description)
    }

    private var description: String {
        let buttons = settings.buttons.isEmpty ? "off" : settings.buttons.map(\.action.title).joined(separator: ", ")
        return "Trackpad. Top edge: \(buttons). Left edge: \(settings.left.title). "
            + "Right edge: \(settings.right.title). Bottom edge: \(settings.bottom.title). Shapes are drawn in the middle."
    }

    private func topStrip(width: CGFloat, height: CGFloat) -> some View {
        let isOff = settings.buttons.isEmpty
        return HStack(spacing: 0) {
            ForEach(settings.buttons) { button in
                Image(systemName: button.action.symbol)
                    .font(.system(size: min(14, height * 0.55)))
                    .frame(maxWidth: .infinity)
            }
        }
        .frame(width: width, height: height)
        .background(tint(isOff ? .gray : EdgeColor.top, isOff: isOff))
    }

    private func sideStrip(_ kind: SliderKind, color: Color, width: CGFloat, height: CGFloat) -> some View {
        let isOff = kind == .off
        return Group {
            if isOff {
                Color.clear
            } else {
                Image(systemName: kind.symbol).font(.system(size: 13))
            }
        }
        .frame(width: width, height: height)
        .background(tint(isOff ? .gray : color, isOff: isOff))
    }

    private func tint(_ color: Color, isOff: Bool) -> some View {
        Rectangle()
            .fill(color.opacity(isOff ? 0.2 : 0.38))
            .overlay(Rectangle().strokeBorder(color.opacity(isOff ? 0.4 : 0.9), lineWidth: 1))
    }
}
