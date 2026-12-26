import HoldEdgeCore
import Foundation
import Testing

@testable import HoldEdge

/// Plays whole gestures, from fingers on the trackpad to what is run and shown, with stand-ins for
/// the parts that would change this Mac.
@MainActor
@Suite struct PadControllerTests {
    private final class FakeActions: ActionPerforming {
        var performed: [PadAction] = []
        var levels: [SliderKind: Double] = [.volume: 0.5, .brightness: 0.5]
        var skipped = 0

        func perform(_ action: PadAction) { performed.append(action) }

        func step(_ slider: SliderKind, by steps: Int) -> Double? {
            if slider == .skip { skipped += steps }
            guard let level = levels[slider] else { return nil }
            levels[slider] = LevelSteps.level(level, movedBy: steps)
            return levels[slider]
        }

        func level(of slider: SliderKind) -> Double? { levels[slider] }
    }

    private final class FakeDisplay: PadDisplaying {
        var shown: [DisplayContent] = []
        var isVisible = false

        func show(_ content: DisplayContent, for seconds: TimeInterval?) {
            shown.append(content)
            isVisible = true
        }

        func hide() { isVisible = false }
    }

    private let actions = FakeActions()
    private let display = FakeDisplay()
    private let controller: PadController

    init() {
        controller = PadController(store: SettingsStore(defaults: nil), actions: actions, display: display)
    }

    /// Draws one finger along these points, lifts it, and lets go of the key.
    private func drag(_ points: [PadPoint]) {
        var engine = GestureEngine(settings: controller.settings)
        engine.begin()
        var time = 100.0
        for point in points {
            let frame = TouchFrame(time: time, touches: [Touch(id: 7, position: point)], pad: .macBook)
            engine.handle(frame).forEach(controller.handle)
            time += 0.01
        }
        engine.handle(TouchFrame(time: time, touches: [], pad: .macBook)).forEach(controller.handle)
        engine.end().forEach(controller.handle)
    }

    private func line(from start: PadPoint, to end: PadPoint, count: Int = 40) -> [PadPoint] {
        (0...count).map { step in
            let part = Double(step) / Double(count)
            return PadPoint(x: start.x + (end.x - start.x) * part, y: start.y + (end.y - start.y) * part)
        }
    }

    private func circle(radius: Double) -> [PadPoint] {
        (0...60).map { step in
            let angle = Double(step) / 60 * 2 * .pi
            return PadPoint(x: 62 + radius * cos(angle), y: 40 + radius * sin(angle))
        }
    }

    @Test func slidingUpTheRightEdgeRaisesTheVolume() {
        drag(line(from: PadPoint(x: 120, y: 60), to: PadPoint(x: 120, y: 48)))
        #expect(abs((actions.levels[.volume] ?? 0) - 0.7) < 0.001)
        #expect(actions.levels[.brightness] == 0.5)
        #expect(display.shown.last == .level(.volume, actions.levels[.volume] ?? 0))
    }

    @Test func slidingDownTheLeftEdgeDimsTheScreen() {
        drag(line(from: PadPoint(x: 4, y: 40), to: PadPoint(x: 4, y: 52)))
        #expect(abs((actions.levels[.brightness] ?? 0) - 0.3) < 0.001)
        #expect(actions.levels[.volume] == 0.5)
    }

    @Test func slidingAlongTheBottomSkips() {
        drag(line(from: PadPoint(x: 40, y: 72), to: PadPoint(x: 60, y: 72)))
        #expect(actions.skipped == 2)
        #expect(display.shown.contains(.skip(forward: true)))
        #expect(!display.shown.contains(.skip(forward: false)))
    }

    @Test func liftingOverAButtonRunsIt() {
        // From the first of five buttons to the fourth.
        drag(line(from: PadPoint(x: 10, y: 5), to: PadPoint(x: 87, y: 5)))
        #expect(actions.performed == [.playPause])
        #expect(display.shown.last == .action(.playPause))
    }

    @Test func slidingOffTheButtonsRunsNothing() {
        drag(line(from: PadPoint(x: 60, y: 5), to: PadPoint(x: 60, y: 45)))
        #expect(actions.performed.isEmpty)
        #expect(!display.isVisible)
    }

    @Test func aTaughtShapeRunsItsAction() {
        controller.startTeaching()
        for radius in [14.0, 16, 18] { drag(circle(radius: radius)) }
        #expect(controller.teaching?.isComplete == true)
        #expect(actions.performed.isEmpty)
        controller.finishTeaching(name: "Circle", action: .missionControl)
        #expect(controller.teaching == nil)

        drag(circle(radius: 20))
        #expect(actions.performed == [.missionControl])
    }

    @Test func anUnknownShapeSaysSo() {
        drag(circle(radius: 16))
        #expect(actions.performed.isEmpty)
        #expect(display.shown.last == .message("Shape not recognised", symbol: "questionmark"))
    }

    @Test func edgesDoNothingWhileAShapeIsBeingTaught() {
        controller.startTeaching()
        drag(line(from: PadPoint(x: 120, y: 60), to: PadPoint(x: 120, y: 20)))
        drag([PadPoint(x: 60, y: 5)])
        #expect(actions.levels[.volume] == 0.5)
        #expect(actions.performed.isEmpty)
        #expect(display.shown.isEmpty)
    }

    @Test func aHiddenDisplayStillRunsActions() {
        controller.settings.showsDisplay = false
        drag([PadPoint(x: 60, y: 5)])
        #expect(actions.performed == [.showDesktop])
        #expect(display.shown.isEmpty)
    }

    @Test func aSliderThatCannotMoveSaysSo() {
        actions.levels[.volume] = nil
        drag(line(from: PadPoint(x: 120, y: 60), to: PadPoint(x: 120, y: 40)))
        #expect(display.shown.last == .message(
            "This sound output has no volume control", symbol: SliderKind.volume.symbol))
    }

    @Test func settingsAreSavedAndReadBack() throws {
        let name = "HoldEdgeTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let first = PadController(store: SettingsStore(defaults: defaults), actions: actions, display: display)
        first.settings.left = .off
        first.settings.holdKey = .rightOption
        let second = PadController(store: SettingsStore(defaults: defaults), actions: actions, display: display)
        #expect(second.settings == first.settings)
        #expect(second.settings.left == .off)
    }
}
