import HoldEdgeCore
import SwiftUI

/// The shapes that have been taught.
struct ShapesTab: View {
    @ObservedObject var controller: PadController
    @ViewState private var isTeaching = false
    @ViewState private var doomed: TaughtShape?

    var body: some View {
        Group {
            if controller.settings.shapes.isEmpty {
                VStack(spacing: 14) {
                    Image(systemName: "scribble")
                        .font(.system(size: 34))
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                    Text("Teach HoldEdge a shape, then draw it to run an action.")
                    teachButton
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                Form {
                    Section {
                        ForEach(controller.settings.shapes) { shape in
                            row(for: shape)
                        }
                        teachButton
                    } footer: {
                        Text("Hold \(controller.settings.holdKey.shortTitle) and draw a shape in the middle of the trackpad to run its action.")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .formStyle(.grouped)
            }
        }
        .sheet(isPresented: $isTeaching) {
            TeachingSheet(controller: controller) { isTeaching = false }
        }
        .alert(
            "Delete \u{201C}\(doomed?.name ?? "")\u{201D}?",
            isPresented: Binding(get: { doomed != nil }, set: { if !$0 { doomed = nil } }),
            presenting: doomed
        ) { shape in
            Button("Delete", role: .destructive) {
                controller.settings.shapes.removeAll { $0.id == shape.id }
            }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text("You would have to teach it again.")
        }
    }

    private var teachButton: some View {
        Button("Teach a Shape…") { isTeaching = true }
    }

    private func row(for shape: TaughtShape) -> some View {
        HStack(spacing: 10) {
            ShapeDrawing(stroke: shape.samples.first ?? [])
                .frame(width: 40, height: 32)
                .accessibilityLabel("Drawing of \(shape.name)")
            TextField("Name", text: value(\.name, of: shape.id, or: ""), prompt: Text("Name"))
                .labelsHidden()
                .textFieldStyle(.roundedBorder)
                .accessibilityLabel("Name of shape")
            ActionPicker(action: value(\.action, of: shape.id, or: .none))
                .accessibilityLabel("Action for \(shape.name)")
            Toggle("Use \(shape.name)", isOn: value(\.isEnabled, of: shape.id, or: false))
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
            Button { doomed = shape } label: { Image(systemName: "trash") }
                .buttonStyle(.borderless)
                .help("Delete \(shape.name)")
                .accessibilityLabel("Delete \(shape.name)")
        }
    }

    /// Finds the shape by its id every time, so that a deleted row can't reach past the end.
    private func value<Value>(
        _ path: WritableKeyPath<TaughtShape, Value>, of id: UUID, or fallback: Value
    ) -> Binding<Value> {
        Binding(
            get: { controller.settings.shapes.first { $0.id == id }?[keyPath: path] ?? fallback },
            set: { new in
                guard let index = controller.settings.shapes.firstIndex(where: { $0.id == id }) else { return }
                controller.settings.shapes[index][keyPath: path] = new
            })
    }
}

/// One drawing, scaled to fit where it is shown.
struct ShapeDrawing: View {
    let stroke: [PadPoint]

    var body: some View {
        Canvas { context, size in
            guard let first = stroke.first else { return }
            let xs = stroke.map(\.x), ys = stroke.map(\.y)
            let minX = xs.min() ?? 0, maxX = xs.max() ?? 0
            let minY = ys.min() ?? 0, maxY = ys.max() ?? 0
            let inset = 3.0
            let scale = min(
                (size.width - 2 * inset) / max(maxX - minX, 1),
                (size.height - 2 * inset) / max(maxY - minY, 1))
            func place(_ point: PadPoint) -> CGPoint {
                CGPoint(
                    x: size.width / 2 + (point.x - (minX + maxX) / 2) * scale,
                    y: size.height / 2 + (point.y - (minY + maxY) / 2) * scale)
            }
            var path = Path()
            path.move(to: place(first))
            stroke.dropFirst().forEach { path.addLine(to: place($0)) }
            context.stroke(path, with: .color(.primary), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
        }
    }
}
