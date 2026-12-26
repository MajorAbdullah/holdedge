import Foundation

/// Turns the fingers on the trackpad into control pad events, between `begin()` and `end()`.
///
/// A gesture is one finger, and where it lands decides what it does for as long as it is down.
public struct GestureEngine: Sendable {
    public var settings: PadSettings

    /// How far below the button row the finger may go before nothing is highlighted.
    private static let buttonSlack = 8.0
    /// A second finger this soon after landing on the buttons means a scroll or a pinch.
    private static let secondFingerWindow: TimeInterval = 0.15
    /// How far a finger in the middle moves before it is drawing rather than tapping.
    private static let strokeStart = 3.0
    private static let pointSpacing = 0.5
    /// How long after a gesture a click is still taken to have come from it.
    private static let claimDuration: TimeInterval = 0.35

    private struct Slider: Sendable {
        var edge: Edge
        var kind: SliderKind
        var last: PadPoint
        /// Movement not yet turned into a step.
        var remainder = 0.0
        var hasStepped = false
    }

    private struct Buttons: Sendable {
        var landedAt: TimeInterval
        var highlighted: Int?
    }

    private struct Stroke: Sendable {
        var points: [PadPoint]
        var isDrawing = false
    }

    private enum Gesture: Sendable {
        case slider(Slider)
        case buttons(Buttons)
        case stroke(Stroke)

        var claimsClick: Bool {
            switch self {
            case .slider, .buttons: true
            case .stroke(let stroke): stroke.isDrawing
            }
        }
    }

    private enum State: Sendable {
        /// Waiting for a finger to land.
        case ready
        case tracking(id: Int, Gesture)
        /// Nothing more happens until every finger has lifted.
        case waitingForLift
    }

    private var isActive = false
    private var state = State.ready
    private var lastTime: TimeInterval = 0
    private var claimedUntil: TimeInterval?

    public init(settings: PadSettings) { self.settings = settings }

    public mutating func begin() {
        guard !isActive else { return }
        isActive = true
        state = .ready
    }

    /// Stops listening, cancelling whatever is in progress. Nothing is pressed or finished.
    public mutating func end() -> [PadEvent] {
        var events: [PadEvent] = []
        if case .tracking(_, let gesture) = state {
            claim(gesture, at: lastTime)
            events = cancel(gesture)
        }
        isActive = false
        state = .ready
        return events
    }

    public mutating func handle(_ frame: TouchFrame) -> [PadEvent] {
        guard isActive else { return [] }
        lastTime = frame.time

        switch state {
        case .waitingForLift:
            if frame.touches.isEmpty { state = .ready }
            return []

        case .ready:
            guard let touch = frame.touches.first else { return [] }
            guard frame.touches.count == 1 else {
                state = .waitingForLift
                return []
            }
            let (gesture, events) = start(touch, in: frame)
            state = .tracking(id: touch.id, gesture)
            return events

        case .tracking(let id, var gesture):
            guard let touch = frame.touches.first(where: { $0.id == id }) else {
                state = frame.touches.isEmpty ? .ready : .waitingForLift
                claim(gesture, at: frame.time)
                return lift(gesture)
            }
            if frame.touches.count > 1, hasDoneNothing(gesture, at: frame.time) {
                state = .waitingForLift
                return cancel(gesture)
            }
            let events = move(&gesture, to: touch.position, pad: frame.pad)
            state = .tracking(id: id, gesture)
            return events
        }
    }

    /// Whether a click arriving now came from a gesture and should be swallowed.
    public func claimsClick(at time: TimeInterval) -> Bool {
        if case .tracking(_, let gesture) = state, gesture.claimsClick { return true }
        guard let claimedUntil else { return false }
        return time <= claimedUntil
    }

    private mutating func claim(_ gesture: Gesture, at time: TimeInterval) {
        if gesture.claimsClick { claimedUntil = time + Self.claimDuration }
    }

    private func start(_ touch: Touch, in frame: TouchFrame) -> (Gesture, [PadEvent]) {
        let point = touch.position
        let width = settings.edgeWidth

        if point.y < width, !settings.buttons.isEmpty {
            let index = buttonIndex(at: point, pad: frame.pad)
            return (.buttons(Buttons(landedAt: frame.time, highlighted: index)), [.buttonHighlighted(index: index)])
        }

        // An edge that is off is not there, so a corner falls to the next edge that reaches it.
        let edges: [(Edge, Bool)] = [
            (.left, point.x < width),
            (.right, point.x > frame.pad.width - width),
            (.bottom, point.y > frame.pad.height - width),
        ]
        for (edge, isInside) in edges where isInside && settings.slider(on: edge) != .off {
            let kind = settings.slider(on: edge)
            return (.slider(Slider(edge: edge, kind: kind, last: point)), [.sliderBegan(edge, kind)])
        }

        return (.stroke(Stroke(points: [point])), [])
    }

    private func move(_ gesture: inout Gesture, to point: PadPoint, pad: PadSize) -> [PadEvent] {
        switch gesture {
        case .slider(var slider):
            slider.remainder += slider.edge == .bottom ? point.x - slider.last.x : slider.last.y - point.y
            slider.last = point
            let length = slider.kind.stepLength
            // The nudge keeps a distance of exactly ten steps from counting as nine.
            let exact = slider.remainder / length
            let steps = Int(exact + (exact < 0 ? -1e-9 : 1e-9))
            var events: [PadEvent] = []
            if steps != 0 {
                slider.remainder -= Double(steps) * length
                slider.hasStepped = true
                events = [.sliderStepped(slider.edge, slider.kind, steps: steps)]
            }
            gesture = .slider(slider)
            return events

        case .buttons(var buttons):
            let index = buttonIndex(at: point, pad: pad)
            guard index != buttons.highlighted else { return [] }
            buttons.highlighted = index
            gesture = .buttons(buttons)
            return [.buttonHighlighted(index: index)]

        case .stroke(var stroke):
            var isNew = false
            if let last = stroke.points.last, last.distance(to: point) >= Self.pointSpacing {
                stroke.points.append(point)
                isNew = true
            }
            var events: [PadEvent] = []
            if stroke.isDrawing {
                if isNew { events = [.strokeChanged(stroke.points)] }
            } else if let first = stroke.points.first, first.distance(to: point) >= Self.strokeStart {
                stroke.isDrawing = true
                events = [.strokeChanged(stroke.points)]
            }
            gesture = .stroke(stroke)
            return events
        }
    }

    private func buttonIndex(at point: PadPoint, pad: PadSize) -> Int? {
        let count = settings.buttons.count
        guard count > 0, pad.width > 0, point.y <= settings.edgeWidth + Self.buttonSlack else { return nil }
        let index = Int((point.x / pad.width * Double(count)).rounded(.down))
        return min(max(index, 0), count - 1)
    }

    private func hasDoneNothing(_ gesture: Gesture, at time: TimeInterval) -> Bool {
        switch gesture {
        case .slider(let slider): !slider.hasStepped
        case .buttons(let buttons): time - buttons.landedAt <= Self.secondFingerWindow
        case .stroke(let stroke): !stroke.isDrawing
        }
    }

    private func lift(_ gesture: Gesture) -> [PadEvent] {
        switch gesture {
        case .slider(let slider):
            [.sliderEnded(slider.edge, slider.kind)]
        case .buttons(let buttons):
            // The buttons may have changed since the highlight was worked out.
            if let index = buttons.highlighted, settings.buttons.indices.contains(index) {
                [.buttonPressed(index: index)]
            } else {
                [.buttonsCancelled]
            }
        case .stroke(let stroke):
            stroke.isDrawing ? [.strokeFinished(stroke.points)] : []
        }
    }

    private func cancel(_ gesture: Gesture) -> [PadEvent] {
        switch gesture {
        case .slider(let slider): [.sliderEnded(slider.edge, slider.kind)]
        case .buttons: [.buttonsCancelled]
        case .stroke(let stroke): stroke.isDrawing ? [.strokeCancelled] : []
        }
    }
}
