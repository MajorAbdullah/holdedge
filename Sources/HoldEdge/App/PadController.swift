import AppKit
import HoldEdgeCore

/// Connects the parts: the hold key starts and stops the touch reader, the engine turns touches
/// into events, and events become actions and something to see on screen.
@MainActor
final class PadController: ObservableObject {
    enum Status: Equatable {
        case ready
        case turnedOff
        case needsPermission
        /// There is no trackpad, or this version of macOS no longer lets it be read.
        case noTrackpad
    }

    @Published var settings: PadSettings {
        didSet {
            guard settings != oldValue else { return }
            store.save(settings)
            engine.settings = settings
            keyMonitor.key = settings.holdKey
            if !settings.isEnabled { keyMonitor.release() }
        }
    }
    @Published private(set) var hasPermission = Permission.isGranted
    /// The shape being taught in Settings, if any. Until it ends, drawings are collected instead
    /// of matched, and the edges and buttons do nothing.
    @Published private(set) var teaching: Teaching?
    /// The drawing under the finger while a shape is being taught.
    @Published private(set) var liveStroke: [PadPoint] = []
    @Published private(set) var padSize = PadSize.macBook

    private let store: SettingsStore
    private let actions: ActionPerforming
    private let display: PadDisplaying
    private let keyMonitor: HoldKeyMonitor
    private let touches = TouchReader()
    private let pointer = PointerLock()
    private var engine: GestureEngine
    private var permissionTimer: Timer?

    init(store: SettingsStore, actions: ActionPerforming, display: PadDisplaying) {
        let settings = store.load()
        self.store = store
        self.actions = actions
        self.display = display
        self.settings = settings
        engine = GestureEngine(settings: settings)
        keyMonitor = HoldKeyMonitor(key: settings.holdKey)

        keyMonitor.onChange = { [weak self] isHeld in self?.keyChanged(isHeld: isHeld) }
        touches.onFrame = { [weak self] frame in self?.handle(frame) }
        pointer.claimsClick = { [weak self] in
            self?.engine.claimsClick(at: ProcessInfo.processInfo.systemUptime) ?? false
        }
    }

    var status: Status {
        if !hasPermission { return .needsPermission }
        if !touches.isAvailable { return .noTrackpad }
        return settings.isEnabled ? .ready : .turnedOff
    }

    /// Starts listening for the hold key, now or as soon as the user allows it.
    func start() {
        checkPermission()
        // macOS does not tell an app when Accessibility access changes, so look now and then.
        let timer = Timer(timeInterval: 2, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.checkPermission() }
        }
        timer.tolerance = 1
        RunLoop.main.add(timer, forMode: .common)
        permissionTimer = timer
    }

    func stop() {
        permissionTimer?.invalidate()
        permissionTimer = nil
        keyMonitor.stop()
    }

    private func checkPermission() {
        let isGranted = Permission.isGranted
        if isGranted != hasPermission { hasPermission = isGranted }
        // Listening from before access was granted hears nothing, so it starts only afterwards.
        if isGranted { keyMonitor.start() } else { keyMonitor.stop() }
    }

    // MARK: Gestures

    private func keyChanged(isHeld: Bool) {
        Diagnostics.current.log("hold key \(isHeld ? "down" : "up")")
        if isHeld {
            // Taking over halfway through a drag would leave whatever is being dragged stuck.
            guard settings.isEnabled, touches.isAvailable, NSEvent.pressedMouseButtons == 0 else { return }
            engine.begin()
            pointer.lock()
            touches.start()
        } else {
            touches.stop()
            pointer.unlock()
            engine.end().forEach(handle)
        }
    }

    private func handle(_ frame: TouchFrame) {
        if padSize != frame.pad { padSize = frame.pad }
        engine.handle(frame).forEach(handle)
    }

    /// Carries out one event. Not private, so that tests can play a gesture through it.
    func handle(_ event: PadEvent) {
        Diagnostics.current.log("\(event)")
        if teaching != nil {
            teach(event)
            return
        }
        switch event {
        case .sliderBegan(_, let slider):
            if let level = actions.level(of: slider) { show(.level(slider, level)) }
        case .sliderStepped(_, let slider, let steps):
            let level = actions.step(slider, by: steps)
            if let level {
                show(.level(slider, level))
            } else if slider == .skip {
                show(.skip(forward: steps > 0), for: 0.9)
            } else {
                let problem = slider == .volume
                    ? "This sound output has no volume control" : "This screen's brightness can't be changed"
                show(.message(problem, symbol: slider.symbol), for: 1.5)
            }
        case .sliderEnded(_, let slider):
            if let level = actions.level(of: slider) { show(.level(slider, level), for: 0.9) }

        case .buttonHighlighted(let index):
            show(.buttons(settings.buttons, highlighted: index))
        case .buttonPressed(let index):
            guard settings.buttons.indices.contains(index) else { return display.hide() }
            run(settings.buttons[index].action)
        case .buttonsCancelled, .strokeCancelled:
            display.hide()

        case .strokeChanged(let stroke):
            show(.drawing(stroke, padSize))
        case .strokeFinished(let stroke):
            if let shape = ShapeRecognizer.match(stroke, in: settings.shapes) {
                run(shape.action)
            } else if ShapeRecognizer.isUsable(stroke) {
                show(.message("Shape not recognised", symbol: "questionmark"), for: 1.2)
            } else {
                display.hide()
            }
        }
    }

    private func run(_ action: PadAction) {
        guard action != .none else { return display.hide() }
        actions.perform(action)
        show(.action(action), for: 1.2)
    }

    private func show(_ content: DisplayContent, for seconds: TimeInterval? = nil) {
        guard settings.showsDisplay else { return }
        display.show(content, for: seconds)
    }

    // MARK: Teaching

    func startTeaching() {
        teaching = Teaching()
        liveStroke = []
    }

    /// Forgets the drawings collected so far and asks for them again.
    func restartTeaching() {
        teaching?.startOver()
        liveStroke = []
    }

    func cancelTeaching() {
        teaching = nil
        liveStroke = []
    }

    /// Saves the shape once it has been drawn enough times.
    func finishTeaching(name: String, action: PadAction) {
        guard let teaching, teaching.isComplete else { return }
        settings.shapes.append(TaughtShape(name: name, samples: teaching.samples, action: action))
        cancelTeaching()
    }

    private func teach(_ event: PadEvent) {
        switch event {
        case .strokeChanged(let stroke):
            liveStroke = stroke
        case .strokeFinished(let stroke):
            liveStroke = []
            teaching?.add(stroke, existing: settings.shapes)
        case .strokeCancelled:
            liveStroke = []
        default:
            break
        }
    }
}
