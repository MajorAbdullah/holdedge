import HoldEdgeCore
import SwiftUI

/// Teaches a new shape, following the drawings as the controller collects them.
struct TeachingSheet: View {
    @ObservedObject var controller: PadController
    let close: () -> Void
    @ViewState private var name = ""
    @ViewState private var action = PadAction.none
    @ViewState private var isSaved = false

    var body: some View {
        TeachingContent(
            holdKey: controller.settings.holdKey.shortTitle,
            blocker: blocker,
            pad: controller.padSize,
            liveStroke: controller.liveStroke,
            samples: controller.teaching?.samples ?? [],
            problem: controller.teaching?.problem,
            name: $name,
            action: $action,
            save: {
                isSaved = true
                controller.finishTeaching(name: name.trimmingCharacters(in: .whitespaces), action: action)
                close()
            },
            drawAgain: controller.restartTeaching,
            cancel: close)
        .onAppear {
            name = defaultName
            controller.startTeaching()
        }
        .onDisappear {
            if !isSaved { controller.cancelTeaching() }
        }
    }

    private var defaultName: String {
        let taken = Set(controller.settings.shapes.map(\.name))
        var number = controller.settings.shapes.count + 1
        while taken.contains("Shape \(number)") { number += 1 }
        return "Shape \(number)"
    }

    private var blocker: String? {
        switch controller.status {
        case .ready: nil
        case .turnedOff: "HoldEdge is off. Turn it on in the General tab to teach a shape."
        case .needsPermission: "HoldEdge needs Accessibility access before it can see your drawing. Allow it from the General tab."
        case .noTrackpad: "HoldEdge can't read a trackpad on this Mac, so it can't see your drawing."
        }
    }
}

/// What the teaching sheet shows, from plain values.
struct TeachingContent: View {
    let holdKey: String
    /// Why nothing can be drawn, or nil when drawing works.
    let blocker: String?
    let pad: PadSize
    let liveStroke: [PadPoint]
    let samples: [[PadPoint]]
    let problem: Teaching.Problem?
    @Binding var name: String
    @Binding var action: PadAction
    let save: () -> Void
    let drawAgain: () -> Void
    let cancel: () -> Void

    private var isComplete: Bool { samples.count >= TaughtShape.samplesNeeded }
    private let padWidth: CGFloat = 300

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Teach a shape")
                .font(.title2.weight(.semibold))

            if let blocker {
                paragraph(blocker)
            } else {
                paragraph(isComplete
                    ? "Got it. Give the shape a name and choose what it does."
                    : "Hold \(holdKey) and draw your shape in the middle of the trackpad, three times.")
                if !isComplete { trackpad.frame(maxWidth: .infinity) }
                slots.frame(maxWidth: .infinity)
                if let message {
                    Label(message, systemImage: "exclamationmark.circle")
                        .fixedSize(horizontal: false, vertical: true)
                }
                if isComplete {
                    Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 10) {
                        GridRow {
                            Text("Name")
                            TextField("Name", text: $name)
                                .labelsHidden()
                                .textFieldStyle(.roundedBorder)
                                .frame(width: 190)
                        }
                        GridRow {
                            Text("Action")
                            ActionPicker(action: $action)
                                .accessibilityLabel("Action")
                        }
                    }
                }
            }

            HStack {
                if blocker == nil, !samples.isEmpty {
                    Button("Draw Again", action: drawAgain)
                }
                Spacer()
                Button("Cancel", role: .cancel, action: cancel)
                    .keyboardShortcut(.cancelAction)
                if blocker == nil, isComplete {
                    Button("Save", action: save)
                        .keyboardShortcut(.defaultAction)
                        .disabled(action == .none || name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
        .padding(24)
        .frame(width: 420)
        .onChange(of: message) { _, message in
            if let message { AccessibilityNotification.Announcement(message).post() }
        }
        .onChange(of: samples.count) { _, count in
            if count > 0 {
                AccessibilityNotification.Announcement("Drawing \(count) of \(TaughtShape.samplesNeeded) kept").post()
            }
        }
    }

    private var message: String? {
        switch problem {
        case nil: nil
        case .tooSmall: "That was too small. Draw it bigger."
        case .tooDifferent: "That didn't match your earlier drawings. Draw the same shape the same way."
        case .alreadyTaught(let name): "That is too much like \u{201C}\(name)\u{201D}. Draw something different."
        }
    }

    private var trackpad: some View {
        let scale = padWidth / pad.width
        let outline = RoundedRectangle(cornerRadius: 14, style: .continuous)
        return Canvas { context, _ in
            guard let first = liveStroke.first else { return }
            var path = Path()
            path.move(to: CGPoint(x: first.x * scale, y: first.y * scale))
            liveStroke.dropFirst().forEach { path.addLine(to: CGPoint(x: $0.x * scale, y: $0.y * scale)) }
            context.stroke(path, with: .color(.accentColor), style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
        }
        .frame(width: padWidth, height: pad.height * scale)
        .background(Color.primary.opacity(0.04), in: outline)
        .overlay(outline.strokeBorder(Color.primary.opacity(0.3), lineWidth: 1))
        .accessibilityElement()
        .accessibilityLabel("Your drawing on the trackpad")
    }

    private var slots: some View {
        HStack(spacing: 12) {
            ForEach(0..<TaughtShape.samplesNeeded, id: \.self) { index in
                let isFilled = index < samples.count
                let outline = RoundedRectangle(cornerRadius: 8, style: .continuous)
                Group {
                    if isFilled {
                        ShapeDrawing(stroke: samples[index]).padding(6)
                    } else {
                        Text("\(index + 1)").foregroundStyle(.secondary)
                    }
                }
                .frame(width: 72, height: 56)
                .background(Color.primary.opacity(isFilled ? 0.08 : 0), in: outline)
                .overlay(outline.strokeBorder(
                    Color.primary.opacity(0.3), style: StrokeStyle(lineWidth: 1, dash: isFilled ? [] : [4])))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Drawing \(index + 1), \(isFilled ? "kept" : "not drawn yet")")
            }
        }
    }

    private func paragraph(_ text: String) -> some View {
        Text(text).fixedSize(horizontal: false, vertical: true)
    }
}
